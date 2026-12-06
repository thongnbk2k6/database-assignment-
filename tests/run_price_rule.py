#!/usr/bin/env python3
"""Run real MySQL integration tests in a disposable, uniquely named database.

Requires PyMySQL (tests/requirements.txt). Connection settings: MYSQL_HOST,
MYSQL_PORT, MYSQL_USER, MYSQL_PASSWORD, or MYSQL_UNIX_SOCKET. Never loads the
schema into cgv_db. Exit 1 means a failed assertion, 2 means a setup/run error.
"""

import argparse
from concurrent.futures import ThreadPoolExecutor, TimeoutError
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path
import re
import sys
from uuid import uuid4

import pymysql


ROOT = Path(__file__).resolve().parents[1]
INSERT_RULE = """INSERT INTO PRICE_RULE
    (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe)
    VALUES ('2D','TOI',%s,%s,100000,%s,%s)"""
OVERLAPS = """SELECT COUNT(*) FROM PRICE_RULE a JOIN PRICE_RULE b
    ON a.MaQuyTac < b.MaQuyTac AND a.MaLoaiVe = b.MaLoaiVe
    AND a.MaLoaiGhe = b.MaLoaiGhe AND a.DinhDangChieu = b.DinhDangChieu
    AND a.KhungGio = b.KhungGio AND a.HieuLucTu < b.HieuLucDen
    AND b.HieuLucTu < a.HieuLucDen"""


def statements(source):
    """Read this repository's SQL scripts, including mysql DELIMITER directives.

    These scripts terminate statements at line ends. Do not use this small
    adapter as a general SQL parser or for arbitrary user input.
    """
    delimiter, buffer = ";", []
    for line in source.splitlines():
        # Strip inline comments, preserving -- inside SQL string literals.
        quote, escaped = None, False
        for index, character in enumerate(line):
            if escaped:
                escaped = False
            elif quote and character == "\\":
                escaped = True
            elif character in ("'", '"', '`'):
                if quote == character:
                    quote = None
                elif quote is None:
                    quote = character
            elif quote is None and line[index:index + 2] == "--":
                line = line[:index]
                break
        if line.lstrip().startswith("--") or not line.strip():
            continue
        if line.strip().upper().startswith("DELIMITER "):
            if buffer:
                raise ValueError("Unterminated SQL before DELIMITER")
            delimiter = line.strip().split()[1]
            continue
        buffer.append(line)
        if line.rstrip().endswith(delimiter):
            yield "\n".join(buffer).rstrip()[:-len(delimiter)]
            buffer = []
    if buffer:
        raise ValueError("Unterminated SQL at end of file")


def connect(database=None):
    options = dict(
        host=os.getenv("MYSQL_HOST", "127.0.0.1"),
        port=int(os.getenv("MYSQL_PORT", "3306")),
        user=os.getenv("MYSQL_USER", "root"),
        password=os.getenv("MYSQL_PASSWORD", "root"),
        charset="utf8mb4", autocommit=True, connect_timeout=5,
        read_timeout=15, write_timeout=15, database=database,
    )
    if os.getenv("MYSQL_UNIX_SOCKET"):
        options["unix_socket"] = os.environ["MYSQL_UNIX_SOCKET"]
    connection = pymysql.connect(**options)
    with connection.cursor() as cursor:
        cursor.execute("SET SESSION innodb_lock_wait_timeout = 5")
    return connection


def execute(connection, sql, params=None):
    with connection.cursor() as cursor:
        cursor.execute(sql, params)
        rows = cursor.fetchall()
        while cursor.nextset():
            cursor.fetchall()
        return rows


def fingerprint(connection):
    """Compare full row contents; AUTO_INCREMENT counters are intentionally ignored."""
    tables = ("PRICE_RULE", "SEAT_TYPE", "TICKET_TYPE", "SHOWTIME", "TICKET")
    return {
        table: sorted(repr(row) for row in execute(connection, f"SELECT * FROM {table}"))
        for table in tables
    }


def record(results, name, passed, expected, actual):
    results.append(dict(TestCase=name, Result="PASS" if passed else "FAIL",
                        Expected=expected, Actual=actual))


def test_concurrent(database, connection, results, kind, isolation):
    """B writes while A is uncommitted; release A if a correct fix makes B wait."""
    seat = execute(connection, "SELECT MaLoaiGhe FROM SEAT_TYPE ORDER BY MaLoaiGhe LIMIT 1")[0][0]
    execute(connection, "INSERT INTO TICKET_TYPE (TenLoaiVe) VALUES (%s)",
            ("Race-" + uuid4().hex,))
    ticket = execute(connection, "SELECT LAST_INSERT_ID()")[0][0]
    if kind == "UPDATE":
        execute(connection, INSERT_RULE, ("2042-01-01", "2042-02-01", seat, ticket))
        first_id = execute(connection, "SELECT LAST_INSERT_ID()")[0][0]
        execute(connection, INSERT_RULE, ("2042-03-01", "2042-04-01", seat, ticket))
        second_id = execute(connection, "SELECT LAST_INSERT_ID()")[0][0]
        sql = "UPDATE PRICE_RULE SET HieuLucTu='2043-01-01', HieuLucDen='2043-02-01' WHERE MaQuyTac=%s"
        first_params, second_params = (first_id,), (second_id,)
    else:
        sql = INSERT_RULE
        first_params = second_params = ("2043-01-01", "2043-02-01", seat, ticket)
        if kind == "INSERT EXPLICIT PK":
            sql = sql.replace("(DinhDangChieu,", "(MaQuyTac,DinhDangChieu,")
            sql = sql.replace("VALUES ('2D'", "VALUES (%s,'2D'")
            first_params = (-2 * ticket,) + first_params
            second_params = (-2 * ticket - 1,) + second_params

    a, b = connect(database), connect(database)
    outcomes = []
    try:
        for session in (a, b):
            execute(session, f"SET SESSION TRANSACTION ISOLATION LEVEL {isolation}")
            session.begin()
        execute(a, sql, first_params)

        def second_writer():
            try:
                execute(b, sql, second_params)
                b.commit()
                return "B committed"
            except pymysql.MySQLError as error:
                b.rollback()
                return f"B error {error.args}"

        with ThreadPoolExecutor(max_workers=1) as pool:
            future = pool.submit(second_writer)
            try:
                # Wait only to distinguish a blocked writer. A blocked writer is
                # released by commit below; timing alone never determines PASS.
                outcomes.append(future.result(timeout=1))
            except TimeoutError:
                outcomes.append("B waited while A uncommitted")
            a.commit()
            outcomes.append("A committed")
            if len(outcomes) == 2 and outcomes[0].startswith("B waited"):
                outcomes.append(future.result(timeout=10))

        pairs = execute(connection, OVERLAPS + " WHERE a.MaLoaiVe=%s", (ticket,))[0][0]
        # Retryable lock errors also preserve RB15. Syntax/connection failures
        # must not make a concurrency test pass accidentally.
        safe_rejection = any(
            ("error (1644," in outcome and "RB15:" in outcome)
            or "error (1213," in outcome or "error (1205," in outcome
            for outcome in outcomes
        )
        passed = pairs == 0 and safe_rejection
        rows = execute(connection, """SELECT MaQuyTac,HieuLucTu,HieuLucDen,MucGia
            FROM PRICE_RULE WHERE MaLoaiVe=%s ORDER BY MaQuyTac""", (ticket,))
        record(results, f"RACE {kind} {isolation}", passed,
               "0 overlap pairs; reject conflicting writer (RB15 or retryable lock error)",
               {"schedule": outcomes, "overlap_pairs": pairs, "rules_after_commits": rows})
    finally:
        a.rollback()
        b.rollback()
        a.close()
        b.close()
        execute(connection, "DELETE FROM PRICE_RULE WHERE MaLoaiVe=%s", (ticket,))
        execute(connection, "DELETE FROM TICKET_TYPE WHERE MaLoaiVe=%s", (ticket,))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path, help="Write detailed JSON results")
    args = parser.parse_args()
    database = "cgv_price_test_" + uuid4().hex
    results, metadata = [], {"database": database, "started_at": datetime.now().astimezone().isoformat()}
    connection, created, run_error = None, False, None
    try:
        connection = connect()
        version, isolation, mode = execute(connection,
            "SELECT VERSION(), @@transaction_isolation, @@sql_mode")[0]
        metadata.update(mysql_version=version, isolation=isolation, sql_mode=mode)
        if not version.startswith("8.") or "MariaDB" in version:
            raise RuntimeError(f"Expected MySQL 8, got {version}")
        # Reserve our unique database first. Never DROP a pre-existing database.
        execute(connection, f"CREATE DATABASE `{database}` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci")
        created = True
        files = ["sql/01_schema.sql", "sql/02_seed.sql",
                 "sql/05_triggers_price_rule.sql", "sql/06_function_ticket_price.sql"]
        metadata["sha256"] = {
            "tests/run_price_rule.py": hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
        }
        for name in files:
            raw = (ROOT / name).read_bytes()
            metadata["sha256"][name] = hashlib.sha256(raw).hexdigest()
            source = re.sub(r"\bcgv_db\b", database, raw.decode("utf-8"))
            for statement in statements(source):
                if statement.upper().startswith(("DROP DATABASE", "CREATE DATABASE")):
                    continue
                execute(connection, statement)
        before = fingerprint(connection)
        pairs = execute(connection, OVERLAPS)[0][0]
        record(results, "SEED RB15", pairs == 0, "0 overlap pairs", pairs)

        name = "tests/price_rule.sql"
        raw = (ROOT / name).read_bytes()
        metadata["sha256"][name] = hashlib.sha256(raw).hexdigest()
        sql_error = None
        for statement in statements(re.sub(r"\bcgv_db\b", database, raw.decode("utf-8"))):
            try:
                execute(connection, statement)
                if statement.strip() == "CALL sp_TestPriceRule_Run()":
                    with connection.cursor(pymysql.cursors.DictCursor) as cursor:
                        cursor.execute("SELECT TestCase, Expected, Actual, Result FROM PriceRule_TestResults ORDER BY ID")
                        results.extend(cursor.fetchall())
            except pymysql.MySQLError as error:
                if statement.strip() != "CALL sp_TestPriceRule_Run()":
                    raise
                with connection.cursor(pymysql.cursors.DictCursor) as cursor:
                    cursor.execute("SELECT TestCase, Expected, Actual, Result FROM PriceRule_TestResults ORDER BY ID")
                    results.extend(cursor.fetchall())
                sql_error = str(error)
                break
        if sql_error and not any(row["Result"] == "FAIL" for row in results):
            raise RuntimeError(sql_error)
        restored = before == fingerprint(connection)
        record(results, "FULL ROW RESTORATION", restored,
               "All rows restored in 5 related tables", restored)
        for isolation_level in ("REPEATABLE READ", "READ COMMITTED"):
            for kind in ("INSERT", "INSERT EXPLICIT PK", "UPDATE"):
                test_concurrent(database, connection, results, kind, isolation_level)
        restored = before == fingerprint(connection)
        record(results, "RESTORATION AFTER CONCURRENCY", restored,
               "All rows restored after concurrency tests", restored)
    except Exception as error:
        run_error = f"{type(error).__name__}: {error}"
        print(run_error, file=sys.stderr)
    finally:
        if connection:
            try:
                connection.rollback()
                if created:
                    execute(connection, f"DROP DATABASE `{database}`")
                    metadata["database_dropped"] = True
            except pymysql.MySQLError as error:
                run_error = run_error or f"Cleanup failed: {error}"
            finally:
                connection.close()
        summary = {"total": len(results), "passed": sum(row["Result"] == "PASS" for row in results),
                   "failed": sum(row["Result"] == "FAIL" for row in results)}
        report = dict(metadata=metadata, summary=summary, error=run_error, results=results)
        if args.report:
            args.report.parent.mkdir(parents=True, exist_ok=True)
            args.report.write_text(json.dumps(report, indent=2, ensure_ascii=False, default=str) + "\n")
        for row in results:
            print(f"{row['Result']:4} {row['TestCase']}")
            if row["Result"] == "FAIL":
                print(f"     Expected: {row['Expected']}\n     Actual: {row['Actual']}")
        print(json.dumps(summary))
    return 2 if run_error else (1 if summary["failed"] else 0)


if __name__ == "__main__":
    sys.exit(main())

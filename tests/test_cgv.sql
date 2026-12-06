-- =====================================================================
-- BO TEST DAY DU - CGV BOOKING SYSTEM (MySQL 8.0.16+)
-- File nay duoc sinh va da chay thuc te tren MySQL 8.0.46.
--
-- NHOM TEST
--   SCHEMA           cau truc: bang, PK, FK, CHECK, index, trigger, routine
--   DATA             rang buoc nghiep vu tren du lieu mau (RB1, RB2, RB8, RB12, RB14, gia ve)
--   CONSTRAINT       hanh vi PK / UNIQUE / NOT NULL / FK / CHECK / CASCADE (kiem tra MA LOI)
--   TRIGGER RB15     chong lan quy tac gia (05_triggers_price_rule.sql)
--   TRIGGER SucChua  suc chua phong (04_triggers_room_capacity.sql)
--   PROCEDURE        sp_ThemPhim / sp_SuaPhim / sp_XoaPhim (03_procedures_movie.sql)
--   FUNCTION         fn_GiaVeApDung (06_function_ticket_price.sql)
--
-- CACH CHAY (database moi, da nap 01..06):
--   docker compose exec -T mysql mysql -uroot -proot --table < tests/test_cgv.sql
--   hoac trong mysql CLI:   source <duong dan>/tests/test_cgv.sql
--   hoac MySQL Workbench:   mo file, chay toan bo (Ctrl+Shift+Enter)
-- KHONG dat file nay trong thu muc sql/ (Docker se chay no khi khoi tao).
-- KHONG dung --force: loi ngoai du kien phai dung script.
--
-- CACH HOAT DONG
--   * Moi ca test chay qua sp_TestDb_Case: bat loi, doc MYSQL_ERRNO / SQLSTATE /
--     MESSAGE_TEXT roi so voi KY VONG. Ca "bi tu choi" chi PASS khi dung ma loi
--     (va dung thong diep neu co), nen lenh go sai cung khong the PASS nham.
--   * Nhom CONSTRAINT / TRIGGER / FUNCTION chay trong MOT giao dich roi ROLLBACK.
--   * Nhom PROCEDURE khong the dung giao dich bao quanh (procedure tu START
--     TRANSACTION / COMMIT), nen dung du lieu tien to 'ZZTC' va tu don o cuoi.
--   * Bang ket qua la MEMORY de khong bi mat khi ROLLBACK; chi ton tai trong phien.
--   * AUTO_INCREMENT co the nhay so sau khi chay (khong anh huong du lieu).
--   * Cuoi script: SIGNAL neu con ca FAIL (script dung voi ERROR 1644).
-- Thong diep tieng Viet cua 03_procedures_movie.sql duoc doi chieu: file phai
-- duoc doc bang UTF-8 (SET NAMES utf8mb4 da co o dau file).
-- =====================================================================

USE cgv_db;
SET NAMES utf8mb4;
-- Cac ca test dung dau nhay kep cho chuoi SQL ben ngoai: tat ANSI_QUOTES.
SET SESSION sql_mode = REPLACE(@@SESSION.sql_mode, 'ANSI_QUOTES', '');

-- Neu lan chay truoc bi dung giua chung (giao dich con mo), huy no.
ROLLBACK;

-- Don du lieu 'ZZTC' con sot tu lan chay truoc bi ngat.
DELETE FROM SHOWTIME WHERE MaPhim IN (SELECT MaPhim FROM MOVIE WHERE TenPhim LIKE 'ZZTC%');
DELETE FROM MOVIE WHERE TenPhim LIKE 'ZZTC%';

DROP PROCEDURE IF EXISTS sp_TestDb_Case;
DROP PROCEDURE IF EXISTS sp_TestDb_Ok;
DROP PROCEDURE IF EXISTS sp_TestDb_Val;
DROP PROCEDURE IF EXISTS sp_TestDb_Err;
DROP PROCEDURE IF EXISTS sp_TestDb_Msg;
DROP PROCEDURE IF EXISTS sp_TestDb_Finish;
DROP TEMPORARY TABLE IF EXISTS tmp_test_results;

CREATE TEMPORARY TABLE tmp_test_results (
    STT      INT AUTO_INCREMENT PRIMARY KEY,
    TestID   VARCHAR(8)   NOT NULL,
    Nhom     VARCHAR(20)  NOT NULL,
    MoTa     VARCHAR(120) NOT NULL,
    MongDoi  VARCHAR(120) NOT NULL,
    ThucTe   VARCHAR(220) NOT NULL,
    KetQua   VARCHAR(4)   NOT NULL
) ENGINE = MEMORY;

DELIMITER $$

-- p_Errno = 0 : lenh phai thanh cong; neu p_Expect khac NULL thi @t_actual phai bang p_Expect.
-- p_Errno > 0 : lenh phai that bai dung ma loi (1644 con phai SQLSTATE 45000);
--               neu p_Msg khac NULL thi thong diep loi phai chua p_Msg.
CREATE PROCEDURE sp_TestDb_Case (
    IN p_ID     VARCHAR(8),
    IN p_Nhom   VARCHAR(20),
    IN p_MoTa   VARCHAR(120),
    IN p_SQL    TEXT,
    IN p_Errno  INT,
    IN p_Msg    VARCHAR(100),
    IN p_Expect VARCHAR(100)
)
BEGIN
    DECLARE v_Errno  INT DEFAULT 0;
    DECLARE v_State  CHAR(5) DEFAULT '00000';
    DECLARE v_Msg    VARCHAR(512) DEFAULT '';
    DECLARE v_Actual VARCHAR(255) DEFAULT NULL;
    DECLARE v_Pass   BOOLEAN DEFAULT FALSE;

    SET @t_actual = NULL;
    SET @t_sql = p_SQL;
    BEGIN
        -- GET DIAGNOSTICS phai la cau dau tien trong handler.
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
            GET DIAGNOSTICS CONDITION 1
                v_Errno = MYSQL_ERRNO,
                v_State = RETURNED_SQLSTATE,
                v_Msg   = MESSAGE_TEXT;

        PREPARE t_stmt FROM @t_sql;
        IF v_Errno = 0 THEN
            EXECUTE t_stmt;
            DEALLOCATE PREPARE t_stmt;
        END IF;
    END;

    SET v_Actual = CAST(@t_actual AS CHAR);

    IF p_Errno = 0 THEN
        SET v_Pass = (v_Errno = 0) AND (p_Expect IS NULL OR v_Actual <=> p_Expect);
    ELSE
        SET v_Pass = (v_Errno = p_Errno)
                 AND (p_Errno <> 1644 OR v_State = '45000')
                 AND (p_Msg IS NULL OR LOCATE(p_Msg, v_Msg) > 0);
    END IF;

    INSERT INTO tmp_test_results (TestID, Nhom, MoTa, MongDoi, ThucTe, KetQua)
    VALUES (
        p_ID, p_Nhom, p_MoTa,
        IF(p_Errno = 0,
           IF(p_Expect IS NULL, 'Thanh cong', CONCAT('Gia tri = ', p_Expect)),
           CONCAT('ERROR ', p_Errno, IF(p_Msg IS NULL, '', CONCAT(' / ', p_Msg)))),
        IF(v_Errno = 0,
           IF(v_Actual IS NULL, 'Thanh cong', CONCAT('Gia tri = ', v_Actual)),
           CONCAT('ERROR ', v_Errno, ' [', v_State, '] ', LEFT(v_Msg, 120))),
        IF(v_Pass, 'PASS', 'FAIL')
    );
END$$

CREATE PROCEDURE sp_TestDb_Ok (IN p_ID VARCHAR(8), IN p_Nhom VARCHAR(20), IN p_MoTa VARCHAR(120), IN p_SQL TEXT)
BEGIN
    CALL sp_TestDb_Case(p_ID, p_Nhom, p_MoTa, p_SQL, 0, NULL, NULL);
END$$

CREATE PROCEDURE sp_TestDb_Val (IN p_ID VARCHAR(8), IN p_Nhom VARCHAR(20), IN p_MoTa VARCHAR(120), IN p_SQL TEXT, IN p_Expect VARCHAR(100))
BEGIN
    CALL sp_TestDb_Case(p_ID, p_Nhom, p_MoTa, p_SQL, 0, NULL, p_Expect);
END$$

CREATE PROCEDURE sp_TestDb_Err (IN p_ID VARCHAR(8), IN p_Nhom VARCHAR(20), IN p_MoTa VARCHAR(120), IN p_SQL TEXT, IN p_Errno INT)
BEGIN
    CALL sp_TestDb_Case(p_ID, p_Nhom, p_MoTa, p_SQL, p_Errno, NULL, NULL);
END$$

CREATE PROCEDURE sp_TestDb_Msg (IN p_ID VARCHAR(8), IN p_Nhom VARCHAR(20), IN p_MoTa VARCHAR(120), IN p_SQL TEXT, IN p_Errno INT, IN p_Msg VARCHAR(100))
BEGIN
    CALL sp_TestDb_Case(p_ID, p_Nhom, p_MoTa, p_SQL, p_Errno, p_Msg, NULL);
END$$

CREATE PROCEDURE sp_TestDb_Finish ()
BEGIN
    DECLARE v_Fail INT;

    SELECT STT, TestID, Nhom, MoTa, MongDoi, ThucTe, KetQua
      FROM tmp_test_results ORDER BY STT;

    SELECT Nhom, COUNT(*) AS Tong, SUM(KetQua = 'PASS') AS Pass, SUM(KetQua = 'FAIL') AS Fail
      FROM tmp_test_results GROUP BY Nhom ORDER BY MIN(STT);

    SELECT COUNT(*) AS Total, SUM(KetQua = 'PASS') AS Passed, SUM(KetQua = 'FAIL') AS Failed
      FROM tmp_test_results;

    SELECT COUNT(*) INTO v_Fail FROM tmp_test_results WHERE KetQua = 'FAIL';
    IF v_Fail > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Bo test CGV co ca FAIL; xem bang ket qua o tren';
    END IF;
END$$

DELIMITER ;

-- =====================================================================
-- A. SCHEMA: cau truc co so du lieu (information_schema)
-- =====================================================================
CALL sp_TestDb_Val('S01','SCHEMA','Database cgv_db dung utf8mb4',
    "SET @t_actual = (SELECT default_character_set_name FROM information_schema.schemata WHERE schema_name = DATABASE())", 'utf8mb4');
CALL sp_TestDb_Val('S02','SCHEMA','Co dung 27 bang',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE')", '27');
CALL sp_TestDb_Val('S03','SCHEMA','Du 27 bang theo ten (khong phan biet hoa thuong)',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE' AND LOWER(table_name) IN ('membership_tier','user_account','customer','admin','cinema','staff','movie','genre','movie_genre','movie_actor','review','screening_room','seat_type','seat','showtime','ticket_type','price_rule','booking','showtime_seat','ticket','product','booking_product','payment','voucher','tier_voucher','booking_voucher','point_history'))", '27');
CALL sp_TestDb_Val('S04','SCHEMA','Moi bang deu la InnoDB',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE' AND engine <> 'InnoDB')", '0');
CALL sp_TestDb_Val('S05','SCHEMA','Ca 27 bang deu co PRIMARY KEY',
    "SET @t_actual = (SELECT COUNT(DISTINCT table_name) FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND constraint_type = 'PRIMARY KEY')", '27');
CALL sp_TestDb_Val('S06','SCHEMA','Co dung 40 FOREIGN KEY',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND constraint_type = 'FOREIGN KEY')", '40');
CALL sp_TestDb_Val('S07','SCHEMA','Du 40 FK theo ten',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND constraint_type = 'FOREIGN KEY' AND LOWER(constraint_name) IN ('fk_customer_user','fk_customer_tier','fk_admin_user','fk_staff_user','fk_staff_cinema','fk_staff_giamsat','fk_cinema_quanly','fk_mg_movie','fk_mg_genre','fk_ma_movie','fk_review_customer','fk_review_movie','fk_room_cinema','fk_seat_room','fk_seat_type','fk_showtime_movie','fk_showtime_room','fk_showtime_admin','fk_price_seattype','fk_price_tickettype','fk_booking_showtime','fk_booking_customer','fk_booking_staff','fk_ss_showtime','fk_ss_seat','fk_ss_booking','fk_ticket_ss','fk_ticket_booking','fk_ticket_type','fk_ticket_staff','fk_bp_booking','fk_bp_product','fk_payment_booking','fk_voucher_admin','fk_tv_tier','fk_tv_voucher','fk_bv_booking','fk_bv_voucher','fk_ph_customer','fk_ph_booking'))", '40');
CALL sp_TestDb_Val('S08','SCHEMA','Du 43 CHECK theo ten',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND constraint_type = 'CHECK' AND LOWER(constraint_name) IN ('chk_tier_nguong','chk_tier_tyle','chk_user_loai','chk_user_trangthai','chk_customer_gt','chk_admin_cap','chk_staff_giamsat','chk_movie_thoiluong','chk_movie_tuoi','chk_movie_trangthai','chk_review_sao','chk_review_tt','chk_room_loai','chk_room_succhua','chk_seat_so','chk_showtime_dd','chk_showtime_tt','chk_price_dd','chk_price_khung','chk_price_hieuluc','chk_price_gia','chk_booking_tt','chk_booking_kenh','chk_booking_diem','chk_booking_han','chk_ss_trangthai','chk_ticket_gia','chk_ticket_tt','chk_ticket_soat','chk_product_gia','chk_bp_sl','chk_bp_gia','chk_payment_pt','chk_payment_tt','chk_payment_tien','chk_payment_cong','chk_voucher_ngay','chk_voucher_muc','chk_voucher_min','chk_voucher_gh','chk_bv_giam','chk_ph_loai','chk_ph_dau'))", '43');
CALL sp_TestDb_Val('S09','SCHEMA','Khong CHECK nao bi tat (ENFORCED)',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND constraint_type = 'CHECK' AND enforced = 'NO')", '0');
CALL sp_TestDb_Val('S10','SCHEMA','Dung 12 FK co ON DELETE CASCADE',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.referential_constraints WHERE constraint_schema = DATABASE() AND delete_rule = 'CASCADE')", '12');
CALL sp_TestDb_Val('S11','SCHEMA','12 FK CASCADE dung la nhung FK du kien',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.referential_constraints WHERE constraint_schema = DATABASE() AND delete_rule = 'CASCADE' AND LOWER(constraint_name) IN ('fk_customer_user','fk_admin_user','fk_mg_movie','fk_ma_movie','fk_review_movie','fk_room_cinema','fk_seat_room','fk_ss_showtime','fk_bp_booking','fk_tv_voucher','fk_bv_booking','fk_ph_customer'))", '12');
CALL sp_TestDb_Val('S12','SCHEMA','Du 5 UNIQUE index nghiep vu',
    "SET @t_actual = (SELECT COUNT(DISTINCT index_name) FROM information_schema.statistics WHERE table_schema = DATABASE() AND non_unique = 0 AND LOWER(index_name) IN ('uq_payment_thanhcong','uq_ticket_ghe','uq_booking_suat','uq_staff_rap','uq_showtime_room'))", '5');
CALL sp_TestDb_Val('S13','SCHEMA','uq_payment_thanhcong la functional index (RB8)',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.statistics WHERE table_schema = DATABASE() AND LOWER(table_name) = 'payment' AND LOWER(index_name) = 'uq_payment_thanhcong' AND expression IS NOT NULL)", '1');
CALL sp_TestDb_Val('S14','SCHEMA','MOVIE.GioiHanDoTuoi la VARCHAR(3)',
    "SET @t_actual = (SELECT character_maximum_length FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'MOVIE' AND column_name = 'GioiHanDoTuoi')", '3');
CALL sp_TestDb_Val('S15','SCHEMA','MOVIE.TrangThaiChieu mac dinh SAP_CHIEU',
    "SET @t_actual = (SELECT column_default FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'MOVIE' AND column_name = 'TrangThaiChieu')", 'SAP_CHIEU');
CALL sp_TestDb_Val('S16','SCHEMA','MOVIE.NgayKhoiChieu NOT NULL',
    "SET @t_actual = (SELECT is_nullable FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'MOVIE' AND column_name = 'NgayKhoiChieu')", 'NO');
CALL sp_TestDb_Val('S17','SCHEMA','USER_ACCOUNT.TrangThai mac dinh HOAT_DONG',
    "SET @t_actual = (SELECT column_default FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'USER_ACCOUNT' AND column_name = 'TrangThai')", 'HOAT_DONG');
CALL sp_TestDb_Val('S18','SCHEMA','USER_ACCOUNT.MatKhauBam VARCHAR(255)',
    "SET @t_actual = (SELECT character_maximum_length FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'USER_ACCOUNT' AND column_name = 'MatKhauBam')", '255');
CALL sp_TestDb_Val('S19','SCHEMA','SCREENING_ROOM.SucChua mac dinh 0',
    "SET @t_actual = (SELECT column_default FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'SCREENING_ROOM' AND column_name = 'SucChua')", '0');
CALL sp_TestDb_Val('S20','SCHEMA','SCREENING_ROOM.SucChua kieu INT',
    "SET @t_actual = (SELECT data_type FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'SCREENING_ROOM' AND column_name = 'SucChua')", 'int');
CALL sp_TestDb_Val('S21','SCHEMA','PRICE_RULE.MucGia DECIMAL(12,0)',
    "SET @t_actual = (SELECT column_type FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'PRICE_RULE' AND column_name = 'MucGia')", 'decimal(12,0)');
CALL sp_TestDb_Val('S22','SCHEMA','TICKET.DonGia DECIMAL(12,0)',
    "SET @t_actual = (SELECT column_type FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'TICKET' AND column_name = 'DonGia')", 'decimal(12,0)');
CALL sp_TestDb_Val('S23','SCHEMA','BOOKING.KenhBan NOT NULL',
    "SET @t_actual = (SELECT is_nullable FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'BOOKING' AND column_name = 'KenhBan')", 'NO');
CALL sp_TestDb_Val('S24','SCHEMA','BOOKING.TrangThai mac dinh CHO_THANH_TOAN',
    "SET @t_actual = (SELECT column_default FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'BOOKING' AND column_name = 'TrangThai')", 'CHO_THANH_TOAN');
CALL sp_TestDb_Val('S25','SCHEMA','PAYMENT.TrangThai mac dinh DANG_XU_LY',
    "SET @t_actual = (SELECT column_default FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'PAYMENT' AND column_name = 'TrangThai')", 'DANG_XU_LY');
CALL sp_TestDb_Val('S26','SCHEMA','VOUCHER.MucGiam DECIMAL(12,2)',
    "SET @t_actual = (SELECT column_type FROM information_schema.columns WHERE table_schema = DATABASE() AND UPPER(table_name) = 'VOUCHER' AND column_name = 'MucGiam')", 'decimal(12,2)');
CALL sp_TestDb_Val('S27','SCHEMA','Trigger trg_ScreeningRoom_BeforeInsert_SucChua (BEFORE INSERT ON SCREENING_ROOM)',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema = DATABASE() AND LOWER(trigger_name) = 'trg_screeningroom_beforeinsert_succhua' AND action_timing = 'BEFORE' AND event_manipulation = 'INSERT' AND UPPER(event_object_table) = 'SCREENING_ROOM')", '1');
CALL sp_TestDb_Val('S28','SCHEMA','Trigger trg_Seat_AfterInsert_SucChua (AFTER INSERT ON SEAT)',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema = DATABASE() AND LOWER(trigger_name) = 'trg_seat_afterinsert_succhua' AND action_timing = 'AFTER' AND event_manipulation = 'INSERT' AND UPPER(event_object_table) = 'SEAT')", '1');
CALL sp_TestDb_Val('S29','SCHEMA','Trigger trg_Seat_AfterDelete_SucChua (AFTER DELETE ON SEAT)',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema = DATABASE() AND LOWER(trigger_name) = 'trg_seat_afterdelete_succhua' AND action_timing = 'AFTER' AND event_manipulation = 'DELETE' AND UPPER(event_object_table) = 'SEAT')", '1');
CALL sp_TestDb_Val('S30','SCHEMA','Trigger trg_Seat_AfterUpdate_SucChua (AFTER UPDATE ON SEAT)',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema = DATABASE() AND LOWER(trigger_name) = 'trg_seat_afterupdate_succhua' AND action_timing = 'AFTER' AND event_manipulation = 'UPDATE' AND UPPER(event_object_table) = 'SEAT')", '1');
CALL sp_TestDb_Val('S31','SCHEMA','Trigger trg_PriceRule_BeforeInsert_Overlap (BEFORE INSERT ON PRICE_RULE)',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema = DATABASE() AND LOWER(trigger_name) = 'trg_pricerule_beforeinsert_overlap' AND action_timing = 'BEFORE' AND event_manipulation = 'INSERT' AND UPPER(event_object_table) = 'PRICE_RULE')", '1');
CALL sp_TestDb_Val('S32','SCHEMA','Trigger trg_PriceRule_BeforeUpdate_Overlap (BEFORE UPDATE ON PRICE_RULE)',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema = DATABASE() AND LOWER(trigger_name) = 'trg_pricerule_beforeupdate_overlap' AND action_timing = 'BEFORE' AND event_manipulation = 'UPDATE' AND UPPER(event_object_table) = 'PRICE_RULE')", '1');
CALL sp_TestDb_Val('S33','SCHEMA','Procedure sp_ThemPhim ton tai',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.routines WHERE routine_schema = DATABASE() AND LOWER(routine_name) = 'sp_themphim' AND routine_type = 'PROCEDURE')", '1');
CALL sp_TestDb_Val('S34','SCHEMA','Procedure sp_SuaPhim ton tai',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.routines WHERE routine_schema = DATABASE() AND LOWER(routine_name) = 'sp_suaphim' AND routine_type = 'PROCEDURE')", '1');
CALL sp_TestDb_Val('S35','SCHEMA','Procedure sp_XoaPhim ton tai',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.routines WHERE routine_schema = DATABASE() AND LOWER(routine_name) = 'sp_xoaphim' AND routine_type = 'PROCEDURE')", '1');
CALL sp_TestDb_Val('S36','SCHEMA','Function fn_GiaVeApDung ton tai',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.routines WHERE routine_schema = DATABASE() AND LOWER(routine_name) = 'fn_giaveapdung' AND routine_type = 'FUNCTION')", '1');
CALL sp_TestDb_Val('S37','SCHEMA','Function fn_GiaVeApDung tra DECIMAL(12,0)',
    "SET @t_actual = (SELECT dtd_identifier FROM information_schema.routines WHERE routine_schema = DATABASE() AND LOWER(routine_name) = 'fn_giaveapdung')", 'decimal(12,0)');
CALL sp_TestDb_Val('S38','SCHEMA','sp_ThemPhim co 13 tham so',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.parameters WHERE specific_schema = DATABASE() AND LOWER(specific_name) = 'sp_themphim' AND ordinal_position > 0)", '13');
CALL sp_TestDb_Val('S39','SCHEMA','sp_SuaPhim co 13 tham so',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.parameters WHERE specific_schema = DATABASE() AND LOWER(specific_name) = 'sp_suaphim' AND ordinal_position > 0)", '13');
CALL sp_TestDb_Val('S40','SCHEMA','sp_XoaPhim co 1 tham so',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.parameters WHERE specific_schema = DATABASE() AND LOWER(specific_name) = 'sp_xoaphim' AND ordinal_position > 0)", '1');
CALL sp_TestDb_Val('S41','SCHEMA','fn_GiaVeApDung co 3 tham so',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.parameters WHERE specific_schema = DATABASE() AND LOWER(specific_name) = 'fn_giaveapdung' AND ordinal_position > 0)", '3');
CALL sp_TestDb_Val('S42','SCHEMA','sp_ThemPhim co tham so OUT p_MaPhim',
    "SET @t_actual = (SELECT COUNT(*) FROM information_schema.parameters WHERE specific_schema = DATABASE() AND LOWER(specific_name) = 'sp_themphim' AND parameter_name = 'p_MaPhim' AND parameter_mode = 'OUT')", '1');

-- =====================================================================
-- B. DATA: rang buoc nghiep vu tren du lieu mau (phai dung ngay sau khi nap seed)
-- =====================================================================
CALL sp_TestDb_Val('D01','DATA','SucChua moi phong = so ghe thuc te (thuoc tinh dan xuat)',
    "SET @t_actual = (SELECT COUNT(*) FROM SCREENING_ROOM r WHERE r.SucChua <> (SELECT COUNT(*) FROM SEAT s WHERE s.MaRap = r.MaRap AND s.SoPhong = r.SoPhong))", '0');
CALL sp_TestDb_Val('D02','DATA','Moi phong mau co 24 ghe',
    "SET @t_actual = (SELECT COUNT(*) FROM SCREENING_ROOM WHERE SucChua <> 24)", '0');
CALL sp_TestDb_Val('D03','DATA','RB14: ghe DA_DAT nao cung co dung 1 ve',
    "SET @t_actual = (SELECT COUNT(*) FROM SHOWTIME_SEAT ss WHERE ss.TrangThaiGhe = 'DA_DAT' AND NOT EXISTS (SELECT 1 FROM TICKET t WHERE t.MaSuatChieu = ss.MaSuatChieu AND t.MaRap = ss.MaRap AND t.SoPhong = ss.SoPhong AND t.KyHieuHang = ss.KyHieuHang AND t.SoGhe = ss.SoGhe AND t.MaDon = ss.MaDon))", '0');
CALL sp_TestDb_Val('D04','DATA','RB14: ve nao cung ung voi ghe DA_DAT cua cung don',
    "SET @t_actual = (SELECT COUNT(*) FROM TICKET t WHERE NOT EXISTS (SELECT 1 FROM SHOWTIME_SEAT ss WHERE ss.MaSuatChieu = t.MaSuatChieu AND ss.MaRap = t.MaRap AND ss.SoPhong = t.SoPhong AND ss.KyHieuHang = t.KyHieuHang AND ss.SoGhe = t.SoGhe AND ss.MaDon = t.MaDon AND ss.TrangThaiGhe = 'DA_DAT'))", '0');
CALL sp_TestDb_Val('D05','DATA','RB8: don DA_THANH_TOAN co dung 1 payment THANH_CONG',
    "SET @t_actual = (SELECT COUNT(*) FROM BOOKING b WHERE b.TrangThai = 'DA_THANH_TOAN' AND (SELECT COUNT(*) FROM PAYMENT p WHERE p.MaDon = b.MaDon AND p.TrangThai = 'THANH_CONG') <> 1)", '0');
CALL sp_TestDb_Val('D06','DATA','Chi don DA_THANH_TOAN moi co ve',
    "SET @t_actual = (SELECT COUNT(*) FROM TICKET t JOIN BOOKING b ON b.MaDon = t.MaDon WHERE b.TrangThai <> 'DA_THANH_TOAN')", '0');
CALL sp_TestDb_Val('D07','DATA','RB12: moi review co ve DA_SU_DUNG cua phim do',
    "SET @t_actual = (SELECT COUNT(*) FROM REVIEW r WHERE NOT EXISTS (SELECT 1 FROM TICKET t JOIN BOOKING b ON b.MaDon = t.MaDon JOIN SHOWTIME s ON s.MaSuatChieu = t.MaSuatChieu WHERE b.MaTKKhachHang = r.MaTKKhachHang AND s.MaPhim = r.MaPhim AND t.TrangThai = 'DA_SU_DUNG'))", '0');
CALL sp_TestDb_Val('D08','DATA','RB2: suat IMAX/4DX chieu dung loai phong',
    "SET @t_actual = (SELECT COUNT(*) FROM SHOWTIME st JOIN SCREENING_ROOM r ON r.MaRap = st.MaRap AND r.SoPhong = st.SoPhong WHERE (st.DinhDangChieu = 'IMAX' AND r.LoaiPhong <> 'IMAX') OR (st.DinhDangChieu = '4DX' AND r.LoaiPhong <> '4DX'))", '0');
CALL sp_TestDb_Val('D09','DATA','RB1: cac suat cung phong cach nhau toi thieu 15 phut',
    "SET @t_actual = (SELECT COUNT(*) FROM SHOWTIME a JOIN MOVIE ma ON ma.MaPhim = a.MaPhim JOIN SHOWTIME b ON b.MaRap = a.MaRap AND b.SoPhong = a.SoPhong AND b.MaSuatChieu > a.MaSuatChieu JOIN MOVIE mb ON mb.MaPhim = b.MaPhim WHERE a.TrangThai <> 'HUY' AND b.TrangThai <> 'HUY' AND a.GioBatDau < DATE_ADD(b.GioBatDau, INTERVAL mb.ThoiLuong + 15 MINUTE) AND b.GioBatDau < DATE_ADD(a.GioBatDau, INTERVAL ma.ThoiLuong + 15 MINUTE))", '0');
CALL sp_TestDb_Val('D10','DATA','RB15: khong co hai quy tac gia chong lan',
    "SET @t_actual = (SELECT COUNT(*) FROM PRICE_RULE a JOIN PRICE_RULE b ON a.MaQuyTac < b.MaQuyTac AND a.MaLoaiVe = b.MaLoaiVe AND a.MaLoaiGhe = b.MaLoaiGhe AND a.DinhDangChieu = b.DinhDangChieu AND a.KhungGio = b.KhungGio AND a.HieuLucTu < b.HieuLucDen AND a.HieuLucDen > b.HieuLucTu)", '0');
CALL sp_TestDb_Val('D11','DATA','DonGia moi ve = fn_GiaVeApDung (13 ve mau)',
    "SET @t_actual = (SELECT COUNT(*) FROM TICKET t JOIN SEAT s ON s.MaRap = t.MaRap AND s.SoPhong = t.SoPhong AND s.KyHieuHang = t.KyHieuHang AND s.SoGhe = t.SoGhe WHERE t.DonGia <> fn_GiaVeApDung(t.MaSuatChieu, s.MaLoaiGhe, t.MaLoaiVe))", '0');
CALL sp_TestDb_Val('D12','DATA','Moi nhan vien (tru quan ly) cung rap voi giam sat',
    "SET @t_actual = (SELECT COUNT(*) FROM STAFF s JOIN STAFF g ON g.MaTaiKhoan = s.MaTKGiamSat WHERE g.MaRap <> s.MaRap)", '0');
CALL sp_TestDb_Val('D13','DATA','Quan ly moi rap thuoc chinh rap do',
    "SET @t_actual = (SELECT COUNT(*) FROM CINEMA c JOIN STAFF s ON s.MaTaiKhoan = c.MaTKQuanLy WHERE s.MaRap <> c.MaRap)", '0');

-- =====================================================================
-- C. CONSTRAINT: PK / UNIQUE / NOT NULL / FK / CHECK / CASCADE (kiem tra dung MA LOI), ROLLBACK cuoi
-- =====================================================================
START TRANSACTION;
-- --- USER_ACCOUNT ---
CALL sp_TestDb_Ok('C01','CONSTRAINT','Them tai khoan CUSTOMER hop le',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan) VALUES ('zz.u1@example.com', '0900000000', 'x', 'Test', 'ZZ', 'CUSTOMER')");
SET @t_u1 = (SELECT MaTaiKhoan FROM USER_ACCOUNT WHERE Email = 'zz.u1@example.com');
CALL sp_TestDb_Ok('C02','CONSTRAINT','Them tai khoan ADMIN hop le',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan) VALUES ('zz.u2@example.com', '0900000000', 'x', 'Test', 'ZZ', 'ADMIN')");
SET @t_u2 = (SELECT MaTaiKhoan FROM USER_ACCOUNT WHERE Email = 'zz.u2@example.com');
CALL sp_TestDb_Ok('C03','CONSTRAINT','Them tai khoan CUSTOMER thu 2 (chua co dong CUSTOMER)',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan) VALUES ('zz.u3@example.com', '0900000000', 'x', 'Test', 'ZZ', 'CUSTOMER')");
SET @t_u3 = (SELECT MaTaiKhoan FROM USER_ACCOUNT WHERE Email = 'zz.u3@example.com');
CALL sp_TestDb_Ok('C04','CONSTRAINT','Them tai khoan ADMIN thu 2',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan) VALUES ('zz.u4@example.com', '0900000000', 'x', 'Test', 'ZZ', 'ADMIN')");
SET @t_u4 = (SELECT MaTaiKhoan FROM USER_ACCOUNT WHERE Email = 'zz.u4@example.com');
CALL sp_TestDb_Val('C05','CONSTRAINT','TrangThai mac dinh = HOAT_DONG',
    "SET @t_actual = (SELECT TrangThai FROM USER_ACCOUNT WHERE MaTaiKhoan = @t_u1)", 'HOAT_DONG');
CALL sp_TestDb_Err('C06','CONSTRAINT','Email trung (UNIQUE)',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan) VALUES ('zz.u1@example.com', '0900000000', 'x', 'Test', 'ZZ', 'CUSTOMER')", 1062);
CALL sp_TestDb_Err('C07','CONSTRAINT','Email trung voi seed (UNIQUE)',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan) VALUES ('admin.quang@cgvdemo.vn', '0900000000', 'x', 'Test', 'ZZ', 'CUSTOMER')", 1062);
CALL sp_TestDb_Err('C08','CONSTRAINT','Trung khoa chinh MaTaiKhoan',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan, MaTaiKhoan) VALUES ('zz.dup@example.com', '0900000000', 'x', 'Test', 'ZZ', 'CUSTOMER', 1)", 1062);
CALL sp_TestDb_Err('C09','CONSTRAINT','Email NULL (NOT NULL)',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan) VALUES (NULL, '0900000000', 'x', 'Test', 'ZZ', 'CUSTOMER')", 1048);
CALL sp_TestDb_Err('C10','CONSTRAINT','SoDienThoai NULL (NOT NULL)',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan) VALUES ('zz.n@example.com', NULL, 'x', 'Test', 'ZZ', 'CUSTOMER')", 1048);
CALL sp_TestDb_Err('C11','CONSTRAINT','LoaiTaiKhoan khong hop le (CHECK)',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan) VALUES ('zz.bad1@example.com', '0900000000', 'x', 'Test', 'ZZ', 'GUEST')", 3819);
CALL sp_TestDb_Err('C12','CONSTRAINT','TrangThai tai khoan khong hop le (CHECK)',
    "INSERT INTO USER_ACCOUNT (Email, SoDienThoai, MatKhauBam, Ho, Ten, LoaiTaiKhoan, TrangThai) VALUES ('zz.bad2@example.com', '0900000000', 'x', 'Test', 'ZZ', 'CUSTOMER', 'DISABLED')", 3819);
-- --- CUSTOMER / ADMIN ---
CALL sp_TestDb_Ok('C13','CONSTRAINT','Them CUSTOMER hop le (GioiTinh NULL duoc phep)',
    "INSERT INTO CUSTOMER (MaTaiKhoan, MaHang) VALUES (@t_u1, 1)");
CALL sp_TestDb_Err('C14','CONSTRAINT','GioiTinh khong hop le (CHECK)',
    "INSERT INTO CUSTOMER (MaTaiKhoan, GioiTinh, MaHang) VALUES (@t_u3, 'XX', 1)", 3819);
CALL sp_TestDb_Err('C15','CONSTRAINT','CUSTOMER tham chieu hang khong ton tai (FK)',
    "INSERT INTO CUSTOMER (MaTaiKhoan, MaHang) VALUES (@t_u3, 99)", 1452);
CALL sp_TestDb_Err('C16','CONSTRAINT','CUSTOMER khong co tai khoan (FK)',
    "INSERT INTO CUSTOMER (MaTaiKhoan, MaHang) VALUES (999999, 1)", 1452);
CALL sp_TestDb_Err('C17','CONSTRAINT','CUSTOMER.MaHang NULL (NOT NULL)',
    "INSERT INTO CUSTOMER (MaTaiKhoan, MaHang) VALUES (@t_u3, NULL)", 1048);
CALL sp_TestDb_Err('C18','CONSTRAINT','Trung khoa chinh CUSTOMER',
    "INSERT INTO CUSTOMER (MaTaiKhoan, MaHang) VALUES (@t_u1, 1)", 1062);
CALL sp_TestDb_Ok('C19','CONSTRAINT','Them ADMIN CapQuyen = 3 (bien tren)',
    "INSERT INTO ADMIN (MaTaiKhoan, CapQuyen) VALUES (@t_u2, 3)");
CALL sp_TestDb_Ok('C20','CONSTRAINT','Them ADMIN khong ghi CapQuyen',
    "INSERT INTO ADMIN (MaTaiKhoan) VALUES (@t_u4)");
CALL sp_TestDb_Val('C21','CONSTRAINT','CapQuyen mac dinh = 1',
    "SET @t_actual = (SELECT CapQuyen FROM ADMIN WHERE MaTaiKhoan = @t_u4)", '1');
CALL sp_TestDb_Err('C22','CONSTRAINT','CapQuyen = 4 (CHECK)',
    "INSERT INTO ADMIN (MaTaiKhoan, CapQuyen) VALUES (@t_u3, 4)", 3819);
CALL sp_TestDb_Err('C23','CONSTRAINT','CapQuyen = 0 (CHECK)',
    "INSERT INTO ADMIN (MaTaiKhoan, CapQuyen) VALUES (@t_u3, 0)", 3819);
CALL sp_TestDb_Err('C24','CONSTRAINT','ADMIN khong co tai khoan (FK)',
    "INSERT INTO ADMIN (MaTaiKhoan, CapQuyen) VALUES (999999, 1)", 1452);
-- --- STAFF / CINEMA (RB13) ---
CALL sp_TestDb_Err('C25','CONSTRAINT','Nhan vien tu giam sat chinh minh (CHECK)',
    "UPDATE STAFF SET MaTKGiamSat = MaTaiKhoan WHERE MaTaiKhoan = 4", 3819);
CALL sp_TestDb_Err('C26','CONSTRAINT','RB13: giam sat vien khac rap (FK ghep)',
    "UPDATE STAFF SET MaTKGiamSat = 6 WHERE MaTaiKhoan = 4", 1452);
CALL sp_TestDb_Err('C27','CONSTRAINT','MaNhanVien trung (UNIQUE)',
    "UPDATE STAFF SET MaNhanVien = 'NV001' WHERE MaTaiKhoan = 4", 1062);
CALL sp_TestDb_Err('C28','CONSTRAINT','Doi MaRap nhan vien dang la quan ly (FK cha)',
    "UPDATE STAFF SET MaRap = 2 WHERE MaTaiKhoan = 3", 1451);
CALL sp_TestDb_Err('C29','CONSTRAINT','RB13: quan ly rap la nhan vien rap khac (FK ghep)',
    "UPDATE CINEMA SET MaTKQuanLy = 7 WHERE MaRap = 1", 1452);
CALL sp_TestDb_Err('C30','CONSTRAINT','Ten rap trung (UNIQUE)',
    "UPDATE CINEMA SET Ten = (SELECT Ten FROM (SELECT Ten FROM CINEMA WHERE MaRap = 2) x) WHERE MaRap = 1", 1062);
CALL sp_TestDb_Err('C31','CONSTRAINT','Ten rap NULL (NOT NULL)',
    "INSERT INTO CINEMA (Ten, SoDienThoai, SoNha, Duong, PhuongXa, QuanHuyen, TinhThanhPho, MaTKQuanLy, NgayBatDauQuanLy) VALUES (NULL, '1', '1', 'a', 'b', 'c', 'd', 3, '2026-01-01')", 1048);
CALL sp_TestDb_Err('C32','CONSTRAINT','Xoa tai khoan nhan vien (STAFF khong CASCADE)',
    "DELETE FROM USER_ACCOUNT WHERE MaTaiKhoan = 3", 1451);
CALL sp_TestDb_Err('C33','CONSTRAINT','Xoa rap con nhan vien/phong/suat (FK cha)',
    "DELETE FROM CINEMA WHERE MaRap = 1", 1451);
-- --- MOVIE / GENRE / MOVIE_GENRE / MOVIE_ACTOR ---
CALL sp_TestDb_Err('C34','CONSTRAINT','ThoiLuong = 0 (CHECK)',
    "INSERT INTO MOVIE (TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu) VALUES ('ZZ c1', 0, '2031-01-01', 'VN')", 3819);
CALL sp_TestDb_Err('C35','CONSTRAINT','ThoiLuong am (CHECK)',
    "INSERT INTO MOVIE (TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu) VALUES ('ZZ c2', -5, '2031-01-01', 'VN')", 3819);
CALL sp_TestDb_Err('C36','CONSTRAINT','GioiHanDoTuoi khong hop le (CHECK)',
    "INSERT INTO MOVIE (TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, GioiHanDoTuoi) VALUES ('ZZ c3', 90, '2031-01-01', 'VN', 'T20')", 3819);
CALL sp_TestDb_Err('C37','CONSTRAINT','TrangThaiChieu khong hop le (CHECK)',
    "INSERT INTO MOVIE (TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, TrangThaiChieu) VALUES ('ZZ c4', 90, '2031-01-01', 'VN', 'DANG_HUY')", 3819);
CALL sp_TestDb_Err('C38','CONSTRAINT','NgonNgu NULL (NOT NULL)',
    "INSERT INTO MOVIE (TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu) VALUES ('ZZ c5', 90, '2031-01-01', NULL)", 1048);
CALL sp_TestDb_Err('C39','CONSTRAINT','TenPhim NULL (NOT NULL)',
    "INSERT INTO MOVIE (TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu) VALUES (NULL, 90, '2031-01-01', 'VN')", 1048);
CALL sp_TestDb_Ok('C40','CONSTRAINT','Them phim toi thieu, ThoiLuong = 1 (bien duoi)',
    "INSERT INTO MOVIE (TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu) VALUES ('ZZ c6', 1, '2031-01-01', 'VN')");
SET @t_mv = (SELECT MaPhim FROM MOVIE WHERE TenPhim = 'ZZ c6');
CALL sp_TestDb_Val('C41','CONSTRAINT','Mac dinh GioiHanDoTuoi=P va TrangThaiChieu=SAP_CHIEU',
    "SET @t_actual = (SELECT CONCAT(GioiHanDoTuoi, '|', TrangThaiChieu) FROM MOVIE WHERE MaPhim = @t_mv)", 'P|SAP_CHIEU');
CALL sp_TestDb_Err('C42','CONSTRAINT','Ten the loai trung (UNIQUE)',
    "INSERT INTO GENRE (TenTheLoai) SELECT TenTheLoai FROM GENRE WHERE MaTheLoai = 8", 1062);
CALL sp_TestDb_Err('C43','CONSTRAINT','MOVIE_GENRE trung khoa chinh ghep',
    "INSERT INTO MOVIE_GENRE (MaPhim, MaTheLoai) VALUES (1, 1)", 1062);
CALL sp_TestDb_Err('C44','CONSTRAINT','MOVIE_GENRE the loai khong ton tai (FK)',
    "INSERT INTO MOVIE_GENRE (MaPhim, MaTheLoai) VALUES (@t_mv, 999)", 1452);
CALL sp_TestDb_Err('C45','CONSTRAINT','MOVIE_GENRE phim khong ton tai (FK)',
    "INSERT INTO MOVIE_GENRE (MaPhim, MaTheLoai) VALUES (999999, 1)", 1452);
CALL sp_TestDb_Err('C46','CONSTRAINT','MOVIE_ACTOR trung (phim, dien vien)',
    "INSERT INTO MOVIE_ACTOR (MaPhim, TenDienVien) VALUES (6, 'Zendaya')", 1062);
CALL sp_TestDb_Err('C47','CONSTRAINT','MOVIE_ACTOR phim khong ton tai (FK)',
    "INSERT INTO MOVIE_ACTOR (MaPhim, TenDienVien) VALUES (999999, 'ZZ')", 1452);
CALL sp_TestDb_Ok('C48','CONSTRAINT','Them the loai cho phim moi',
    "INSERT INTO MOVIE_GENRE (MaPhim, MaTheLoai) VALUES (@t_mv, 1)");
CALL sp_TestDb_Ok('C49','CONSTRAINT','Them dien vien cho phim moi',
    "INSERT INTO MOVIE_ACTOR (MaPhim, TenDienVien) VALUES (@t_mv, 'ZZ Actor')");
CALL sp_TestDb_Ok('C50','CONSTRAINT','Xoa phim moi',
    "DELETE FROM MOVIE WHERE MaPhim = @t_mv");
CALL sp_TestDb_Val('C51','CONSTRAINT','CASCADE: the loai va dien vien bi xoa theo phim',
    "SET @t_actual = (SELECT (SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim = @t_mv) + (SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim = @t_mv))", '0');
CALL sp_TestDb_Err('C52','CONSTRAINT','Xoa phim dang co suat chieu (FK cha)',
    "DELETE FROM MOVIE WHERE MaPhim = 2", 1451);
-- --- REVIEW ---
CALL sp_TestDb_Ok('C53','CONSTRAINT','Them review hop le',
    "INSERT INTO REVIEW (MaTKKhachHang, MaPhim, SoSao) VALUES (19, 1, 5)");
CALL sp_TestDb_Val('C54','CONSTRAINT','TrangThaiHienThi mac dinh = CHO_DUYET',
    "SET @t_actual = (SELECT TrangThaiHienThi FROM REVIEW WHERE MaTKKhachHang = 19 AND MaPhim = 1)", 'CHO_DUYET');
CALL sp_TestDb_Err('C55','CONSTRAINT','SoSao = 0 (CHECK)',
    "INSERT INTO REVIEW (MaTKKhachHang, MaPhim, SoSao) VALUES (19, 2, 0)", 3819);
CALL sp_TestDb_Err('C56','CONSTRAINT','SoSao = 6 (CHECK)',
    "INSERT INTO REVIEW (MaTKKhachHang, MaPhim, SoSao) VALUES (19, 2, 6)", 3819);
CALL sp_TestDb_Err('C57','CONSTRAINT','TrangThaiHienThi khong hop le (CHECK)',
    "INSERT INTO REVIEW (MaTKKhachHang, MaPhim, SoSao, TrangThaiHienThi) VALUES (19, 2, 5, 'PUBLIC')", 3819);
CALL sp_TestDb_Err('C58','CONSTRAINT','Mot khach chi review mot phim mot lan (PK ghep)',
    "INSERT INTO REVIEW (MaTKKhachHang, MaPhim, SoSao) VALUES (11, 2, 3)", 1062);
CALL sp_TestDb_Err('C59','CONSTRAINT','Nguoi review khong phai CUSTOMER (FK)',
    "INSERT INTO REVIEW (MaTKKhachHang, MaPhim, SoSao) VALUES (3, 1, 5)", 1452);
CALL sp_TestDb_Err('C60','CONSTRAINT','Review phim khong ton tai (FK)',
    "INSERT INTO REVIEW (MaTKKhachHang, MaPhim, SoSao) VALUES (19, 999999, 5)", 1452);
-- --- SCREENING_ROOM / SEAT_TYPE / SEAT ---
CALL sp_TestDb_Err('C61','CONSTRAINT','LoaiPhong khong hop le (CHECK)',
    "INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong) VALUES (1, 90, 'VIP')", 3819);
CALL sp_TestDb_Err('C62','CONSTRAINT','SucChua am (CHECK)',
    "UPDATE SCREENING_ROOM SET SucChua = -1 WHERE MaRap = 1 AND SoPhong = 1", 3819);
CALL sp_TestDb_Err('C63','CONSTRAINT','Phong thuoc rap khong ton tai (FK)',
    "INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong) VALUES (999, 1, 'THUONG')", 1452);
CALL sp_TestDb_Err('C64','CONSTRAINT','Trung khoa chinh phong (rap, so phong)',
    "INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong) VALUES (1, 1, 'THUONG')", 1062);
CALL sp_TestDb_Err('C65','CONSTRAINT','SoGhe = 0 (CHECK)',
    "INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (1, 1, 'Z', 0, 1)", 3819);
CALL sp_TestDb_Err('C66','CONSTRAINT','Ghe thuoc loai ghe khong ton tai (FK)',
    "INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (1, 1, 'Z', 1, 99)", 1452);
CALL sp_TestDb_Err('C67','CONSTRAINT','Ghe thuoc phong khong ton tai (FK)',
    "INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (1, 99, 'Z', 1, 1)", 1452);
CALL sp_TestDb_Err('C68','CONSTRAINT','Trung khoa chinh ghe',
    "INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (1, 1, 'A', 1, 1)", 1062);
CALL sp_TestDb_Err('C69','CONSTRAINT','Ten loai ghe trung (UNIQUE)',
    "INSERT INTO SEAT_TYPE (TenLoaiGhe) SELECT TenLoaiGhe FROM SEAT_TYPE WHERE MaLoaiGhe = 1", 1062);
CALL sp_TestDb_Err('C70','CONSTRAINT','Xoa loai ghe dang duoc dung (FK cha)',
    "DELETE FROM SEAT_TYPE WHERE MaLoaiGhe = 1", 1451);
CALL sp_TestDb_Ok('C71','CONSTRAINT','Them phong moi',
    "INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong) VALUES (1, 90, 'THUONG')");
CALL sp_TestDb_Ok('C72','CONSTRAINT','Them 2 ghe vao phong moi',
    "INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (1, 90, 'A', 1, 1), (1, 90, 'A', 2, 1)");
CALL sp_TestDb_Ok('C73','CONSTRAINT','Xoa phong moi',
    "DELETE FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 90");
CALL sp_TestDb_Val('C74','CONSTRAINT','CASCADE: ghe bi xoa theo phong',
    "SET @t_actual = (SELECT COUNT(*) FROM SEAT WHERE MaRap = 1 AND SoPhong = 90)", '0');
-- --- SHOWTIME / SHOWTIME_SEAT (RB4) ---
CALL sp_TestDb_Err('C75','CONSTRAINT','DinhDangChieu khong hop le (CHECK)',
    "INSERT INTO SHOWTIME (GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES ('2031-01-01 10:00:00', '5D', 'MO_BAN', 8, 1, 1, 1)", 3819);
CALL sp_TestDb_Err('C76','CONSTRAINT','TrangThai suat khong hop le (CHECK)',
    "INSERT INTO SHOWTIME (GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES ('2031-01-01 10:00:00', '2D', 'SAP_CHIEU', 8, 1, 1, 1)", 3819);
CALL sp_TestDb_Err('C77','CONSTRAINT','Suat chieu phim khong ton tai (FK)',
    "INSERT INTO SHOWTIME (GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES ('2031-01-01 10:00:00', '2D', 'MO_BAN', 999999, 1, 1, 1)", 1452);
CALL sp_TestDb_Err('C78','CONSTRAINT','Suat chieu o phong khong ton tai (FK)',
    "INSERT INTO SHOWTIME (GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES ('2031-01-01 10:00:00', '2D', 'MO_BAN', 8, 1, 99, 1)", 1452);
CALL sp_TestDb_Err('C79','CONSTRAINT','Nguoi tao suat khong phai ADMIN (FK)',
    "INSERT INTO SHOWTIME (GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES ('2031-01-01 10:00:00', '2D', 'MO_BAN', 8, 1, 1, 3)", 1452);
CALL sp_TestDb_Err('C80','CONSTRAINT','GioBatDau NULL (NOT NULL)',
    "INSERT INTO SHOWTIME (GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES (NULL, '2D', 'MO_BAN', 8, 1, 1, 1)", 1048);
CALL sp_TestDb_Ok('C81','CONSTRAINT','Them suat chieu hop le',
    "INSERT INTO SHOWTIME (GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES ('2031-01-01 10:00:00', '2D', 'MO_BAN', 8, 1, 1, 1)");
SET @t_st = (SELECT MAX(MaSuatChieu) FROM SHOWTIME);
CALL sp_TestDb_Err('C82','CONSTRAINT','Trung khoa chinh suat chieu',
    "INSERT INTO SHOWTIME (MaSuatChieu, GioBatDau, DinhDangChieu, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES (@t_st, '2031-02-01 10:00:00', '2D', 8, 1, 1, 1)", 1062);
CALL sp_TestDb_Ok('C83','CONSTRAINT','Sinh 24 ghe cho suat moi',
    "INSERT INTO SHOWTIME_SEAT (MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) SELECT @t_st, MaRap, SoPhong, KyHieuHang, SoGhe FROM SEAT WHERE MaRap = 1 AND SoPhong = 1");
CALL sp_TestDb_Val('C84','CONSTRAINT','SHOWTIME_SEAT co 24 dong',
    "SET @t_actual = (SELECT COUNT(*) FROM SHOWTIME_SEAT WHERE MaSuatChieu = @t_st)", '24');
CALL sp_TestDb_Ok('C85','CONSTRAINT','Xoa suat chieu moi',
    "DELETE FROM SHOWTIME WHERE MaSuatChieu = @t_st");
CALL sp_TestDb_Val('C86','CONSTRAINT','CASCADE: ghe suat chieu bi xoa theo suat',
    "SET @t_actual = (SELECT COUNT(*) FROM SHOWTIME_SEAT WHERE MaSuatChieu = @t_st)", '0');
CALL sp_TestDb_Err('C87','CONSTRAINT','Xoa suat da co don dat (BOOKING khong CASCADE)',
    "DELETE FROM SHOWTIME WHERE MaSuatChieu = 9", 1451);
-- --- TICKET_TYPE / SEAT_TYPE rieng cho test gia ---
CALL sp_TestDb_Ok('C88','CONSTRAINT','Them loai ghe test',
    "INSERT INTO SEAT_TYPE (TenLoaiGhe) VALUES ('ZZTC seat')");
SET @t_seat = (SELECT MaLoaiGhe FROM SEAT_TYPE WHERE TenLoaiGhe = 'ZZTC seat');
CALL sp_TestDb_Ok('C89','CONSTRAINT','Them loai ve test',
    "INSERT INTO TICKET_TYPE (TenLoaiVe) VALUES ('ZZTC ticket')");
SET @t_tk = (SELECT MaLoaiVe FROM TICKET_TYPE WHERE TenLoaiVe = 'ZZTC ticket');
CALL sp_TestDb_Err('C90','CONSTRAINT','Ten loai ve trung (UNIQUE)',
    "INSERT INTO TICKET_TYPE (TenLoaiVe) SELECT TenLoaiVe FROM TICKET_TYPE WHERE MaLoaiVe = 1", 1062);
-- --- PRICE_RULE (CHECK / FK; khoang thoi gian khong dung chung voi quy tac khac) ---
CALL sp_TestDb_Ok('C91','CONSTRAINT','Them quy tac gia hop le',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'SANG', '2030-01-01', '2030-02-01', 100000, @t_seat, @t_tk)");
CALL sp_TestDb_Err('C92','CONSTRAINT','MucGia = 0 (CHECK)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'SANG', '2031-01-01', '2031-02-01', 0, @t_seat, @t_tk)", 3819);
CALL sp_TestDb_Err('C93','CONSTRAINT','MucGia am (CHECK)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'SANG', '2031-01-01', '2031-02-01', -1, @t_seat, @t_tk)", 3819);
CALL sp_TestDb_Err('C94','CONSTRAINT','HieuLucTu > HieuLucDen (CHECK)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'SANG', '2031-02-01', '2031-01-01', 1000, @t_seat, @t_tk)", 3819);
CALL sp_TestDb_Err('C95','CONSTRAINT','HieuLucTu = HieuLucDen (CHECK)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'SANG', '2031-01-01', '2031-01-01', 1000, @t_seat, @t_tk)", 3819);
CALL sp_TestDb_Err('C96','CONSTRAINT','KhungGio khong hop le (CHECK)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'DEM', '2031-01-01', '2031-02-01', 1000, @t_seat, @t_tk)", 3819);
CALL sp_TestDb_Err('C97','CONSTRAINT','DinhDangChieu khong hop le (CHECK)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('5D', 'SANG', '2031-01-01', '2031-02-01', 1000, @t_seat, @t_tk)", 3819);
CALL sp_TestDb_Err('C98','CONSTRAINT','MucGia NULL (NOT NULL)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'SANG', '2031-01-01', '2031-02-01', NULL, @t_seat, @t_tk)", 1048);
CALL sp_TestDb_Err('C99','CONSTRAINT','Quy tac gia loai ghe khong ton tai (FK)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'SANG', '2031-01-01', '2031-02-01', 1000, 88888, @t_tk)", 1452);
CALL sp_TestDb_Err('C100','CONSTRAINT','Quy tac gia loai ve khong ton tai (FK)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'SANG', '2031-01-01', '2031-02-01', 1000, @t_seat, 88888)", 1452);
-- --- BOOKING (CHECK kenh ban, RB4 voi SHOWTIME) ---
CALL sp_TestDb_Ok('C101','CONSTRAINT','Don ONLINE hop le (co khach, khong co nhan vien)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKKhachHang) VALUES ('ZZTC-B1', 'ONLINE', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 5, 11)");
SET @t_bk1 = (SELECT MaDon FROM BOOKING WHERE MaDatVe = 'ZZTC-B1');
CALL sp_TestDb_Ok('C102','CONSTRAINT','Don TAI_QUAY khach le (co nhan vien, khong khach)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKNhanVienLap) VALUES ('ZZTC-B2', 'TAI_QUAY', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 5, 4)");
SET @t_bk2 = (SELECT MaDon FROM BOOKING WHERE MaDatVe = 'ZZTC-B2');
CALL sp_TestDb_Ok('C103','CONSTRAINT','Don TAI_QUAY co ca khach va nhan vien',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKKhachHang, MaTKNhanVienLap) VALUES ('ZZTC-B3', 'TAI_QUAY', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 5, 11, 4)");
CALL sp_TestDb_Val('C104','CONSTRAINT','TrangThai don mac dinh = CHO_THANH_TOAN',
    "SET @t_actual = (SELECT TrangThai FROM BOOKING WHERE MaDon = @t_bk1)", 'CHO_THANH_TOAN');
CALL sp_TestDb_Err('C105','CONSTRAINT','ONLINE khong co khach hang (CHECK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu) VALUES ('ZZTC-E1', 'ONLINE', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 5)", 3819);
CALL sp_TestDb_Err('C106','CONSTRAINT','ONLINE co nhan vien lap (CHECK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKKhachHang, MaTKNhanVienLap) VALUES ('ZZTC-E2', 'ONLINE', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 5, 11, 4)", 3819);
CALL sp_TestDb_Err('C107','CONSTRAINT','TAI_QUAY khong co nhan vien (CHECK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKKhachHang) VALUES ('ZZTC-E3', 'TAI_QUAY', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 5, 11)", 3819);
CALL sp_TestDb_Err('C108','CONSTRAINT','KenhBan khong hop le (CHECK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKKhachHang) VALUES ('ZZTC-E4', 'WEB', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 5, 11)", 3819);
CALL sp_TestDb_Err('C109','CONSTRAINT','TrangThai don khong hop le (CHECK)',
    "INSERT INTO BOOKING (MaDatVe, TrangThai, KenhBan, HanGiuCho, MaSuatChieu, MaTKKhachHang) VALUES ('ZZTC-E5', 'DANG_CHO', 'ONLINE', '2099-01-01', 5, 11)", 3819);
CALL sp_TestDb_Err('C110','CONSTRAINT','SoDiemSuDung am (CHECK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, HanGiuCho, SoDiemSuDung, MaSuatChieu, MaTKKhachHang) VALUES ('ZZTC-E6', 'ONLINE', '2099-01-01', -1, 5, 11)", 3819);
CALL sp_TestDb_Err('C111','CONSTRAINT','Dung diem nhung khong co khach (CHECK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, HanGiuCho, SoDiemSuDung, MaSuatChieu, MaTKNhanVienLap) VALUES ('ZZTC-E7', 'TAI_QUAY', '2099-01-01', 5, 5, 4)", 3819);
CALL sp_TestDb_Err('C112','CONSTRAINT','HanGiuCho = ThoiDiemTao (CHECK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKKhachHang) VALUES ('ZZTC-E8', 'ONLINE', '2026-11-20 10:00:00', '2026-11-20 10:00:00', 5, 11)", 3819);
CALL sp_TestDb_Err('C113','CONSTRAINT','HanGiuCho truoc ThoiDiemTao (CHECK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKKhachHang) VALUES ('ZZTC-E9', 'ONLINE', '2026-11-20 10:00:00', '2026-11-20 09:00:00', 5, 11)", 3819);
CALL sp_TestDb_Err('C114','CONSTRAINT','MaDatVe trung (UNIQUE)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKKhachHang) VALUES ('BK20261030001', 'ONLINE', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 5, 11)", 1062);
CALL sp_TestDb_Err('C115','CONSTRAINT','MaDatVe NULL (NOT NULL)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, HanGiuCho, MaSuatChieu, MaTKKhachHang) VALUES (NULL, 'ONLINE', '2099-01-01', 5, 11)", 1048);
CALL sp_TestDb_Err('C116','CONSTRAINT','Don cua suat khong ton tai (FK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKKhachHang) VALUES ('ZZTC-F1', 'ONLINE', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 999999, 11)", 1452);
CALL sp_TestDb_Err('C117','CONSTRAINT','Khach dat don khong phai CUSTOMER (FK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKKhachHang) VALUES ('ZZTC-F2', 'ONLINE', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 5, 3)", 1452);
CALL sp_TestDb_Err('C118','CONSTRAINT','Nhan vien lap don khong phai STAFF (FK)',
    "INSERT INTO BOOKING (MaDatVe, KenhBan, ThoiDiemTao, HanGiuCho, MaSuatChieu, MaTKNhanVienLap) VALUES ('ZZTC-F3', 'TAI_QUAY', '2026-11-20 10:00:00', '2026-11-20 10:10:00', 5, 11)", 1452);
-- --- SHOWTIME_SEAT: CHECK trang thai ghe + RB4 (suat 5, phong 1/1) ---
CALL sp_TestDb_Err('C119','CONSTRAINT','TRONG -> DA_DAT nhung khong co don (CHECK)',
    "UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT' WHERE MaSuatChieu = 5 AND MaRap = 1 AND SoPhong = 1 AND KyHieuHang = 'A' AND SoGhe = 1", 3819);
CALL sp_TestDb_Err('C120','CONSTRAINT','DANG_GIU co don nhung khong co han giu (CHECK)',
    "UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DANG_GIU', MaDon = @t_bk1 WHERE MaSuatChieu = 5 AND MaRap = 1 AND SoPhong = 1 AND KyHieuHang = 'A' AND SoGhe = 1", 3819);
CALL sp_TestDb_Err('C121','CONSTRAINT','TRONG nhung van gan don (CHECK)',
    "UPDATE SHOWTIME_SEAT SET MaDon = @t_bk1 WHERE MaSuatChieu = 5 AND MaRap = 1 AND SoPhong = 1 AND KyHieuHang = 'A' AND SoGhe = 1", 3819);
CALL sp_TestDb_Err('C122','CONSTRAINT','DA_DAT con han giu (CHECK)',
    "UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = @t_bk1, ThoiDiemHetHanGiu = '2099-01-01' WHERE MaSuatChieu = 5 AND MaRap = 1 AND SoPhong = 1 AND KyHieuHang = 'A' AND SoGhe = 1", 3819);
CALL sp_TestDb_Err('C123','CONSTRAINT','TrangThaiGhe khong hop le (CHECK)',
    "UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'HONG' WHERE MaSuatChieu = 5 AND MaRap = 1 AND SoPhong = 1 AND KyHieuHang = 'A' AND SoGhe = 1", 3819);
CALL sp_TestDb_Ok('C124','CONSTRAINT','Giu cho hop le: DANG_GIU + don + han giu',
    "UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DANG_GIU', MaDon = @t_bk1, ThoiDiemHetHanGiu = '2099-01-01' WHERE MaSuatChieu = 5 AND MaRap = 1 AND SoPhong = 1 AND KyHieuHang = 'A' AND SoGhe = 1");
CALL sp_TestDb_Ok('C125','CONSTRAINT','Dat cho hop le: DA_DAT + don, het han giu NULL',
    "UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = @t_bk1, ThoiDiemHetHanGiu = NULL WHERE MaSuatChieu = 5 AND MaRap = 1 AND SoPhong = 1 AND KyHieuHang = 'A' AND SoGhe = 2");
CALL sp_TestDb_Err('C126','CONSTRAINT','RB4: ghe cua suat 5 gan cho don cua suat 6 (FK ghep)',
    "UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 6 WHERE MaSuatChieu = 5 AND MaRap = 1 AND SoPhong = 1 AND KyHieuHang = 'A' AND SoGhe = 3", 1452);
CALL sp_TestDb_Err('C127','CONSTRAINT','RB4: suat 5 nhung ghe cua phong khac (FK ghep suat-phong)',
    "INSERT INTO SHOWTIME_SEAT (MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES (5, 2, 1, 'A', 1)", 1452);
CALL sp_TestDb_Err('C128','CONSTRAINT','Ghe suat chieu khong co trong SEAT (FK)',
    "INSERT INTO SHOWTIME_SEAT (MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES (5, 1, 1, 'Z', 9)", 1452);
CALL sp_TestDb_Err('C129','CONSTRAINT','Trung khoa chinh ghe suat chieu',
    "INSERT INTO SHOWTIME_SEAT (MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES (5, 1, 1, 'A', 1)", 1062);
CALL sp_TestDb_Err('C130','CONSTRAINT','Ghe cua suat khong ton tai (FK)',
    "INSERT INTO SHOWTIME_SEAT (MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES (999999, 1, 1, 'A', 1)", 1452);
-- --- TICKET (RB4, UNIQUE ghe, CHECK soat ve) ---
CALL sp_TestDb_Err('C131','CONSTRAINT','Ve DA_SU_DUNG thieu thoi diem/nhan vien soat (CHECK)',
    "UPDATE TICKET SET TrangThai = 'DA_SU_DUNG' WHERE MaVe = 8", 3819);
CALL sp_TestDb_Err('C132','CONSTRAINT','Ve DA_SU_DUNG bo nhan vien soat (CHECK)',
    "UPDATE TICKET SET MaTKNhanVienSoat = NULL WHERE MaVe = 1", 3819);
CALL sp_TestDb_Err('C133','CONSTRAINT','Ve DA_HUY ma van con thong tin soat (CHECK)',
    "UPDATE TICKET SET TrangThai = 'DA_HUY' WHERE MaVe = 1", 3819);
CALL sp_TestDb_Err('C134','CONSTRAINT','DonGia ve am (CHECK)',
    "UPDATE TICKET SET DonGia = -1 WHERE MaVe = 8", 3819);
CALL sp_TestDb_Err('C135','CONSTRAINT','TrangThai ve khong hop le (CHECK)',
    "UPDATE TICKET SET TrangThai = 'DA_CHECKIN' WHERE MaVe = 8", 3819);
CALL sp_TestDb_Err('C136','CONSTRAINT','Nhan vien soat la khach hang (FK)',
    "UPDATE TICKET SET TrangThai = 'DA_SU_DUNG', ThoiDiemSoat = '2026-11-03 19:55:00', MaTKNhanVienSoat = 11 WHERE MaVe = 8", 1452);
CALL sp_TestDb_Ok('C137','CONSTRAINT','Soat ve hop le',
    "UPDATE TICKET SET TrangThai = 'DA_SU_DUNG', ThoiDiemSoat = '2026-11-03 19:55:00', MaTKNhanVienSoat = 8 WHERE MaVe = 8");
CALL sp_TestDb_Ok('C138','CONSTRAINT','Huy ve chua dung hop le',
    "UPDATE TICKET SET TrangThai = 'DA_HUY' WHERE MaVe = 9");
CALL sp_TestDb_Err('C139','CONSTRAINT','Hai ve cung mot ghe cua mot suat (UNIQUE uq_ticket_ghe)',
    "INSERT INTO TICKET (MaQR, DonGia, MaDon, MaLoaiVe, MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES ('ZZTC-QR1', 210000, 5, 1, 3, 2, 2, 'C', 2)", 1062);
CALL sp_TestDb_Err('C140','CONSTRAINT','MaQR trung (UNIQUE)',
    "INSERT INTO TICKET (MaQR, DonGia, MaDon, MaLoaiVe, MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES ('QR-1-1-2-C3-0001', 210000, 5, 1, 3, 2, 2, 'A', 1)", 1062);
CALL sp_TestDb_Err('C141','CONSTRAINT','MaQR NULL (NOT NULL)',
    "INSERT INTO TICKET (MaQR, DonGia, MaDon, MaLoaiVe, MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES (NULL, 210000, 5, 1, 3, 2, 2, 'A', 1)", 1048);
CALL sp_TestDb_Err('C142','CONSTRAINT','RB4: don cua suat 1 nhung ghe cua suat 3 (FK ghep)',
    "INSERT INTO TICKET (MaQR, DonGia, MaDon, MaLoaiVe, MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES ('ZZTC-QR2', 210000, 1, 1, 3, 2, 2, 'A', 1)", 1452);
CALL sp_TestDb_Err('C143','CONSTRAINT','Ve cho ghe khong co trong SHOWTIME_SEAT (FK)',
    "INSERT INTO TICKET (MaQR, DonGia, MaDon, MaLoaiVe, MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES ('ZZTC-QR3', 210000, 5, 1, 3, 2, 2, 'Z', 1)", 1452);
CALL sp_TestDb_Err('C144','CONSTRAINT','Ve thuoc loai ve khong ton tai (FK)',
    "INSERT INTO TICKET (MaQR, DonGia, MaDon, MaLoaiVe, MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES ('ZZTC-QR4', 210000, 5, 99, 3, 2, 2, 'A', 1)", 1452);
-- --- PRODUCT / BOOKING_PRODUCT ---
CALL sp_TestDb_Err('C145','CONSTRAINT','DonGia san pham am (CHECK)',
    "INSERT INTO PRODUCT (Ten, DonGia) VALUES ('ZZTC prod neg', -1)", 3819);
CALL sp_TestDb_Err('C146','CONSTRAINT','Ten san pham trung (UNIQUE)',
    "INSERT INTO PRODUCT (Ten, DonGia) SELECT Ten, DonGia FROM PRODUCT WHERE MaSanPham = 1", 1062);
CALL sp_TestDb_Ok('C147','CONSTRAINT','Them san pham, khong ghi DangBan',
    "INSERT INTO PRODUCT (Ten, DonGia) VALUES ('ZZTC prod', 1000)");
CALL sp_TestDb_Val('C148','CONSTRAINT','DangBan mac dinh = 1',
    "SET @t_actual = (SELECT DangBan FROM PRODUCT WHERE Ten = 'ZZTC prod')", '1');
CALL sp_TestDb_Err('C149','CONSTRAINT','SoLuong = 0 (CHECK)',
    "UPDATE BOOKING_PRODUCT SET SoLuong = 0 WHERE MaDon = 1 AND MaSanPham = 4", 3819);
CALL sp_TestDb_Err('C150','CONSTRAINT','DonGia mon trong don am (CHECK)',
    "UPDATE BOOKING_PRODUCT SET DonGia = -1 WHERE MaDon = 1 AND MaSanPham = 4", 3819);
CALL sp_TestDb_Err('C151','CONSTRAINT','Trung khoa chinh (don, san pham)',
    "INSERT INTO BOOKING_PRODUCT (MaDon, MaSanPham, SoLuong, DonGia) VALUES (1, 4, 1, 89000)", 1062);
CALL sp_TestDb_Err('C152','CONSTRAINT','San pham khong ton tai (FK)',
    "INSERT INTO BOOKING_PRODUCT (MaDon, MaSanPham, SoLuong, DonGia) VALUES (@t_bk2, 999, 1, 1000)", 1452);
CALL sp_TestDb_Err('C153','CONSTRAINT','Don khong ton tai (FK)',
    "INSERT INTO BOOKING_PRODUCT (MaDon, MaSanPham, SoLuong, DonGia) VALUES (999999, 1, 1, 1000)", 1452);
CALL sp_TestDb_Ok('C154','CONSTRAINT','Them mon vao don khach le',
    "INSERT INTO BOOKING_PRODUCT (MaDon, MaSanPham, SoLuong, DonGia) VALUES (@t_bk2, 1, 2, 59000)");
CALL sp_TestDb_Ok('C155','CONSTRAINT','Them voucher vao don khach le',
    "INSERT INTO BOOKING_VOUCHER (MaDon, MaVoucher, SoTienGiam) VALUES (@t_bk2, 'GIAM20K', 20000)");
CALL sp_TestDb_Ok('C156','CONSTRAINT','Xoa don khach le',
    "DELETE FROM BOOKING WHERE MaDon = @t_bk2");
CALL sp_TestDb_Val('C157','CONSTRAINT','CASCADE: mon va voucher bi xoa theo don',
    "SET @t_actual = (SELECT (SELECT COUNT(*) FROM BOOKING_PRODUCT WHERE MaDon = @t_bk2) + (SELECT COUNT(*) FROM BOOKING_VOUCHER WHERE MaDon = @t_bk2))", '0');
-- --- PAYMENT (RB8: moi don toi da 1 giao dich THANH_CONG) ---
CALL sp_TestDb_Err('C158','CONSTRAINT','PhuongThuc khong hop le (CHECK)',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('CASH', 1000, 'THAT_BAI', 'ZZTC-P1', 6)", 3819);
CALL sp_TestDb_Err('C159','CONSTRAINT','TrangThai thanh toan khong hop le (CHECK)',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('MOMO', 1000, 'DONE', 'ZZTC-P2', 6)", 3819);
CALL sp_TestDb_Err('C160','CONSTRAINT','SoTien = 0 (CHECK)',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('MOMO', 0, 'THAT_BAI', 'ZZTC-P3', 6)", 3819);
CALL sp_TestDb_Err('C161','CONSTRAINT','SoTien am (CHECK)',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('MOMO', -1, 'THAT_BAI', 'ZZTC-P4', 6)", 3819);
CALL sp_TestDb_Err('C162','CONSTRAINT','TIEN_MAT khong co ma cong thanh toan (CHECK)',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('TIEN_MAT', 1000, 'THAT_BAI', 'ZZTC-P5', 6)", 3819);
CALL sp_TestDb_Err('C163','CONSTRAINT','Ma giao dich cong thanh toan trung (UNIQUE)',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('MOMO', 1000, 'THAT_BAI', 'MOMO-20261030-0001', 6)", 1062);
CALL sp_TestDb_Err('C164','CONSTRAINT','RB8: don 1 da co giao dich THANH_CONG (uq_payment_thanhcong)',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('MOMO', 1000, 'THANH_CONG', 'ZZTC-P6', 1)", 1062);
CALL sp_TestDb_Ok('C165','CONSTRAINT','Don 1 co them giao dich THAT_BAI van duoc',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('MOMO', 1000, 'THAT_BAI', 'ZZTC-P7', 1)");
CALL sp_TestDb_Ok('C166','CONSTRAINT','Don 1 co them giao dich DANG_XU_LY van duoc',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('MOMO', 1000, 'DANG_XU_LY', 'ZZTC-P8', 1)");
CALL sp_TestDb_Ok('C167','CONSTRAINT','Don 6 (chua tra tien) thanh toan THANH_CONG lan dau',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('VNPAY', 400000, 'THANH_CONG', 'ZZTC-P9', 6)");
CALL sp_TestDb_Err('C168','CONSTRAINT','RB8: don 6 thanh toan THANH_CONG lan thu hai',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('VNPAY', 400000, 'THANH_CONG', 'ZZTC-P10', 6)", 1062);
CALL sp_TestDb_Ok('C169','CONSTRAINT','Tien mat khong ma cong (NULL) hop le',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('TIEN_MAT', 1000, 'THAT_BAI', NULL, 11)");
CALL sp_TestDb_Err('C170','CONSTRAINT','Thanh toan cho don khong ton tai (FK)',
    "INSERT INTO PAYMENT (PhuongThuc, SoTien, TrangThai, MaGiaoDichCongThanhToan, MaDon) VALUES ('MOMO', 1000, 'THAT_BAI', 'ZZTC-P11', 999999)", 1452);
CALL sp_TestDb_Ok('C171','CONSTRAINT','Doi giao dich THAT_BAI thanh THANH_CONG cho don khac',
    "UPDATE PAYMENT SET TrangThai = 'THANH_CONG' WHERE MaGiaoDich = 8");
CALL sp_TestDb_Err('C172','CONSTRAINT','RB8 qua UPDATE: don 2 da co giao dich THANH_CONG',
    "UPDATE PAYMENT SET TrangThai = 'THANH_CONG' WHERE MaGiaoDich = 2", 1062);
-- --- VOUCHER / TIER_VOUCHER / BOOKING_VOUCHER / MEMBERSHIP_TIER ---
CALL sp_TestDb_Ok('C173','CONSTRAINT','Voucher PHAN_TRAM hop le, gioi han NULL',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV1', 'PHAN_TRAM', 10, 0, NULL, '2030-01-01', '2030-02-01', 1)");
CALL sp_TestDb_Ok('C174','CONSTRAINT','Voucher PHAN_TRAM = 100 (bien tren)',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV2', 'PHAN_TRAM', 100, 0, 5, '2030-01-01', '2030-02-01', 1)");
CALL sp_TestDb_Ok('C175','CONSTRAINT','Voucher SO_TIEN hop le',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV3', 'SO_TIEN', 5000, 0, 5, '2030-01-01', '2030-02-01', 1)");
CALL sp_TestDb_Err('C176','CONSTRAINT','PHAN_TRAM > 100 (CHECK)',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV4', 'PHAN_TRAM', 101, 0, 5, '2030-01-01', '2030-02-01', 1)", 3819);
CALL sp_TestDb_Err('C177','CONSTRAINT','PHAN_TRAM = 0 (CHECK)',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV4', 'PHAN_TRAM', 0, 0, 5, '2030-01-01', '2030-02-01', 1)", 3819);
CALL sp_TestDb_Err('C178','CONSTRAINT','SO_TIEN = 0 (CHECK)',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV4', 'SO_TIEN', 0, 0, 5, '2030-01-01', '2030-02-01', 1)", 3819);
CALL sp_TestDb_Err('C179','CONSTRAINT','HinhThucGiamGia khong hop le (CHECK)',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV4', 'KHAC', 10, 0, 5, '2030-01-01', '2030-02-01', 1)", 3819);
CALL sp_TestDb_Err('C180','CONSTRAINT','NgayKetThuc <= NgayBatDau (CHECK)',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV4', 'SO_TIEN', 10, 0, 5, '2030-02-01', '2030-01-01', 1)", 3819);
CALL sp_TestDb_Err('C181','CONSTRAINT','GiaTriDonToiThieu am (CHECK)',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV4', 'SO_TIEN', 10, -1, 5, '2030-01-01', '2030-02-01', 1)", 3819);
CALL sp_TestDb_Err('C182','CONSTRAINT','GioiHanSoLanDung = 0 (CHECK)',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV4', 'SO_TIEN', 10, 0, 0, '2030-01-01', '2030-02-01', 1)", 3819);
CALL sp_TestDb_Err('C183','CONSTRAINT','Ma voucher trung (PK)',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('GIAM20K', 'SO_TIEN', 10, 0, 5, '2030-01-01', '2030-02-01', 1)", 1062);
CALL sp_TestDb_Err('C184','CONSTRAINT','Nguoi tao voucher khong phai ADMIN (FK)',
    "INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES ('ZZV4', 'SO_TIEN', 10, 0, 5, '2030-01-01', '2030-02-01', 3)", 1452);
CALL sp_TestDb_Err('C185','CONSTRAINT','SoTienGiam = 0 (CHECK)',
    "INSERT INTO BOOKING_VOUCHER (MaDon, MaVoucher, SoTienGiam) VALUES (1, 'GIAM20K', 0)", 3819);
CALL sp_TestDb_Err('C186','CONSTRAINT','BOOKING_VOUCHER trung (don, voucher)',
    "INSERT INTO BOOKING_VOUCHER (MaDon, MaVoucher, SoTienGiam) VALUES (2, 'GIAM20K', 1000)", 1062);
CALL sp_TestDb_Err('C187','CONSTRAINT','BOOKING_VOUCHER voucher khong ton tai (FK)',
    "INSERT INTO BOOKING_VOUCHER (MaDon, MaVoucher, SoTienGiam) VALUES (1, 'KHONGCO', 1000)", 1452);
CALL sp_TestDb_Err('C188','CONSTRAINT','Xoa voucher da dung trong don (FK cha)',
    "DELETE FROM VOUCHER WHERE MaVoucher = 'GIAM20K'", 1451);
CALL sp_TestDb_Err('C189','CONSTRAINT','TIER_VOUCHER trung',
    "INSERT INTO TIER_VOUCHER (MaHang, MaVoucher) VALUES (1, 'GIAM20K')", 1062);
CALL sp_TestDb_Err('C190','CONSTRAINT','TIER_VOUCHER hang khong ton tai (FK)',
    "INSERT INTO TIER_VOUCHER (MaHang, MaVoucher) VALUES (99, 'ZZV1')", 1452);
CALL sp_TestDb_Ok('C191','CONSTRAINT','Gan voucher moi cho hang 1',
    "INSERT INTO TIER_VOUCHER (MaHang, MaVoucher) VALUES (1, 'ZZV1')");
CALL sp_TestDb_Ok('C192','CONSTRAINT','Xoa voucher moi',
    "DELETE FROM VOUCHER WHERE MaVoucher = 'ZZV1'");
CALL sp_TestDb_Val('C193','CONSTRAINT','CASCADE: TIER_VOUCHER bi xoa theo voucher',
    "SET @t_actual = (SELECT COUNT(*) FROM TIER_VOUCHER WHERE MaVoucher = 'ZZV1')", '0');
CALL sp_TestDb_Err('C194','CONSTRAINT','NguongChiTieu am (CHECK)',
    "INSERT INTO MEMBERSHIP_TIER (TenHang, NguongChiTieu, TyLeTichDiem) VALUES ('ZZ tier', -1, 5)", 3819);
CALL sp_TestDb_Err('C195','CONSTRAINT','TyLeTichDiem > 100 (CHECK)',
    "INSERT INTO MEMBERSHIP_TIER (TenHang, NguongChiTieu, TyLeTichDiem) VALUES ('ZZ tier', 0, 101)", 3819);
CALL sp_TestDb_Err('C196','CONSTRAINT','TyLeTichDiem am (CHECK)',
    "INSERT INTO MEMBERSHIP_TIER (TenHang, NguongChiTieu, TyLeTichDiem) VALUES ('ZZ tier', 0, -1)", 3819);
CALL sp_TestDb_Err('C197','CONSTRAINT','Ten hang thanh vien trung (UNIQUE)',
    "INSERT INTO MEMBERSHIP_TIER (TenHang, NguongChiTieu, TyLeTichDiem) SELECT TenHang, 0, 1 FROM MEMBERSHIP_TIER WHERE MaHang = 1", 1062);
CALL sp_TestDb_Err('C198','CONSTRAINT','Xoa hang dang co khach (FK cha)',
    "DELETE FROM MEMBERSHIP_TIER WHERE MaHang = 1", 1451);
-- --- POINT_HISTORY + CASCADE day chuyen USER_ACCOUNT -> CUSTOMER -> POINT_HISTORY ---
CALL sp_TestDb_Err('C199','CONSTRAINT','TICH voi so diem am (CHECK)',
    "INSERT INTO POINT_HISTORY (MaTKKhachHang, SoThuTu, LoaiBienDong, SoDiemThayDoi) VALUES (11, 90, 'TICH', -10)", 3819);
CALL sp_TestDb_Err('C200','CONSTRAINT','TIEU voi so diem duong (CHECK)',
    "INSERT INTO POINT_HISTORY (MaTKKhachHang, SoThuTu, LoaiBienDong, SoDiemThayDoi) VALUES (11, 90, 'TIEU', 10)", 3819);
CALL sp_TestDb_Err('C201','CONSTRAINT','DIEU_CHINH voi 0 diem (CHECK)',
    "INSERT INTO POINT_HISTORY (MaTKKhachHang, SoThuTu, LoaiBienDong, SoDiemThayDoi) VALUES (11, 90, 'DIEU_CHINH', 0)", 3819);
CALL sp_TestDb_Err('C202','CONSTRAINT','LoaiBienDong khong hop le (CHECK)',
    "INSERT INTO POINT_HISTORY (MaTKKhachHang, SoThuTu, LoaiBienDong, SoDiemThayDoi) VALUES (11, 90, 'CONG', 10)", 3819);
CALL sp_TestDb_Err('C203','CONSTRAINT','Trung khoa chinh (khach, so thu tu)',
    "INSERT INTO POINT_HISTORY (MaTKKhachHang, SoThuTu, LoaiBienDong, SoDiemThayDoi) VALUES (11, 1, 'TICH', 10)", 1062);
CALL sp_TestDb_Err('C204','CONSTRAINT','POINT_HISTORY cua tai khoan khong phai CUSTOMER (FK)',
    "INSERT INTO POINT_HISTORY (MaTKKhachHang, SoThuTu, LoaiBienDong, SoDiemThayDoi) VALUES (3, 1, 'TICH', 10)", 1452);
CALL sp_TestDb_Ok('C205','CONSTRAINT','Ghi TICH cho khach moi',
    "INSERT INTO POINT_HISTORY (MaTKKhachHang, SoThuTu, LoaiBienDong, SoDiemThayDoi) VALUES (@t_u1, 1, 'TICH', 10)");
CALL sp_TestDb_Ok('C206','CONSTRAINT','Ghi DIEU_CHINH am cho khach moi (duoc phep)',
    "INSERT INTO POINT_HISTORY (MaTKKhachHang, SoThuTu, LoaiBienDong, SoDiemThayDoi) VALUES (@t_u1, 2, 'DIEU_CHINH', -5)");
CALL sp_TestDb_Ok('C207','CONSTRAINT','Xoa tai khoan khach moi',
    "DELETE FROM USER_ACCOUNT WHERE MaTaiKhoan = @t_u1");
CALL sp_TestDb_Val('C208','CONSTRAINT','CASCADE 2 tang: CUSTOMER va POINT_HISTORY bi xoa theo tai khoan',
    "SET @t_actual = (SELECT (SELECT COUNT(*) FROM CUSTOMER WHERE MaTaiKhoan = @t_u1) + (SELECT COUNT(*) FROM POINT_HISTORY WHERE MaTKKhachHang = @t_u1))", '0');
CALL sp_TestDb_Err('C209','CONSTRAINT','Xoa khach da co don/review (FK cha)',
    "DELETE FROM USER_ACCOUNT WHERE MaTaiKhoan = 11", 1451);
CALL sp_TestDb_Err('C210','CONSTRAINT','Xoa admin da tao suat chieu (FK cha qua CASCADE)',
    "DELETE FROM USER_ACCOUNT WHERE MaTaiKhoan = 1", 1451);
ROLLBACK;
CALL sp_TestDb_Val('C211','CONSTRAINT','Sau ROLLBACK: du lieu mau con nguyen (khong con tai khoan ZZ)',
    "SET @t_actual = (SELECT COUNT(*) FROM USER_ACCOUNT WHERE Email LIKE 'zz.%')", '0');
CALL sp_TestDb_Val('C212','CONSTRAINT','Sau ROLLBACK: khong con don ZZTC',
    "SET @t_actual = (SELECT COUNT(*) FROM BOOKING WHERE MaDatVe LIKE 'ZZTC%')", '0');

-- =====================================================================
-- D. TRIGGER RB15: chong lan quy tac gia (chi tiet hon xem tests/price_rule.sql)
-- =====================================================================
START TRANSACTION;
CALL sp_TestDb_Ok('R01','TRIGGER RB15','Tao loai ghe test',
    "INSERT INTO SEAT_TYPE (TenLoaiGhe) VALUES ('ZZTC seat')");
SET @t_seat = (SELECT MaLoaiGhe FROM SEAT_TYPE WHERE TenLoaiGhe = 'ZZTC seat');
CALL sp_TestDb_Ok('R02','TRIGGER RB15','Tao loai ve test',
    "INSERT INTO TICKET_TYPE (TenLoaiVe) VALUES ('ZZTC ticket')");
SET @t_tk = (SELECT MaLoaiVe FROM TICKET_TYPE WHERE TenLoaiVe = 'ZZTC ticket');
CALL sp_TestDb_Ok('R03','TRIGGER RB15','INSERT quy tac dau tien',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2030-01-01', '2030-02-01', 100000, @t_seat, @t_tk)");
SET @t_rule = (SELECT MAX(MaQuyTac) FROM PRICE_RULE WHERE MaLoaiGhe = @t_seat AND MaLoaiVe = @t_tk);
CALL sp_TestDb_Msg('R04','TRIGGER RB15','INSERT trung hoan toan',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2030-01-01', '2030-02-01', 100000, @t_seat, @t_tk)", 1644, 'RB15:');
CALL sp_TestDb_Msg('R05','TRIGGER RB15','INSERT giao nhau ben trai',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2029-12-15', '2030-01-15', 120000, @t_seat, @t_tk)", 1644, 'RB15:');
CALL sp_TestDb_Msg('R06','TRIGGER RB15','INSERT giao nhau ben phai',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2030-01-15', '2030-02-15', 120000, @t_seat, @t_tk)", 1644, 'RB15:');
CALL sp_TestDb_Msg('R07','TRIGGER RB15','INSERT khoang moi nam trong khoang cu',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2030-01-10', '2030-01-20', 120000, @t_seat, @t_tk)", 1644, 'RB15:');
CALL sp_TestDb_Msg('R08','TRIGGER RB15','INSERT khoang moi bao khoang cu',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2029-12-01', '2030-03-01', 120000, @t_seat, @t_tk)", 1644, 'RB15:');
CALL sp_TestDb_Ok('R09','TRIGGER RB15','INSERT tiep giap truoc (nua mo, khong chong lan)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2029-12-01', '2030-01-01', 90000, @t_seat, @t_tk)");
CALL sp_TestDb_Ok('R10','TRIGGER RB15','INSERT tiep giap sau',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2030-02-01', '2030-03-01', 110000, @t_seat, @t_tk)");
CALL sp_TestDb_Ok('R11','TRIGGER RB15','Cung thoi gian, khac loai ghe',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2030-01-01', '2030-02-01', 100000, 1, @t_tk)");
CALL sp_TestDb_Ok('R12','TRIGGER RB15','Cung thoi gian, khac loai ve',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2030-01-01', '2030-02-01', 100000, @t_seat, 1)");
CALL sp_TestDb_Ok('R13','TRIGGER RB15','Cung thoi gian, khac dinh dang',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('3D', 'TOI', '2030-01-01', '2030-02-01', 100000, @t_seat, @t_tk)");
CALL sp_TestDb_Ok('R14','TRIGGER RB15','Cung thoi gian, khac khung gio',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'CHIEU', '2030-01-01', '2030-02-01', 100000, @t_seat, @t_tk)");
CALL sp_TestDb_Msg('R15','TRIGGER RB15','UPDATE keo dai HieuLucDen gay chong lan',
    "UPDATE PRICE_RULE SET HieuLucDen = '2030-02-15' WHERE MaQuyTac = @t_rule", 1644, 'RB15:');
CALL sp_TestDb_Msg('R16','TRIGGER RB15','UPDATE doi sang khung gio da co quy tac chong lan',
    "UPDATE PRICE_RULE SET KhungGio = 'CHIEU' WHERE MaQuyTac = @t_rule", 1644, 'RB15:');
CALL sp_TestDb_Msg('R17','TRIGGER RB15','UPDATE doi loai ghe thanh trung dieu kien',
    "UPDATE PRICE_RULE SET MaLoaiGhe = 1 WHERE MaQuyTac = @t_rule", 1644, 'RB15:');
CALL sp_TestDb_Ok('R18','TRIGGER RB15','UPDATE chi doi MucGia (khong tu xung dot voi chinh no)',
    "UPDATE PRICE_RULE SET MucGia = 105000 WHERE MaQuyTac = @t_rule");
CALL sp_TestDb_Ok('R19','TRIGGER RB15','UPDATE giu nguyen khoang thoi gian',
    "UPDATE PRICE_RULE SET HieuLucTu = HieuLucTu WHERE MaQuyTac = @t_rule");
CALL sp_TestDb_Ok('R20','TRIGGER RB15','UPDATE thu hep khoang',
    "UPDATE PRICE_RULE SET HieuLucDen = '2030-01-31' WHERE MaQuyTac = @t_rule");
CALL sp_TestDb_Err('R21','TRIGGER RB15','INSERT khoang rong khong bi bao nham la RB15 (CHECK)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2035-01-15', '2035-01-15', 100000, @t_seat, @t_tk)", 3819);
CALL sp_TestDb_Err('R22','TRIGGER RB15','INSERT khoang nguoc khong bi bao nham la RB15 (CHECK)',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2035-01-20', '2035-01-10', 100000, @t_seat, @t_tk)", 3819);
CALL sp_TestDb_Msg('R23','TRIGGER RB15','INSERT nhieu dong, mot dong chong lan -> ca cau lenh that bai',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2030-05-01', '2030-06-01', 1000, @t_seat, @t_tk), ('2D', 'TOI', '2030-01-10', '2030-01-20', 1000, @t_seat, @t_tk)", 1644, 'RB15:');
CALL sp_TestDb_Val('R24','TRIGGER RB15','Cau lenh INSERT bi tu choi khong de lai dong nao',
    "SET @t_actual = (SELECT COUNT(*) FROM PRICE_RULE WHERE MaLoaiGhe = @t_seat AND HieuLucTu = '2030-05-01')", '0');
CALL sp_TestDb_Ok('R25','TRIGGER RB15','DELETE quy tac duoc phep',
    "DELETE FROM PRICE_RULE WHERE MaQuyTac = @t_rule");
CALL sp_TestDb_Ok('R26','TRIGGER RB15','Them lai dung khoang vua xoa',
    "INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES ('2D', 'TOI', '2030-01-01', '2030-01-31', 100000, @t_seat, @t_tk)");
CALL sp_TestDb_Val('R27','TRIGGER RB15','Sau toan bo thao tac: khong co hai quy tac chong lan',
    "SET @t_actual = (SELECT COUNT(*) FROM PRICE_RULE a JOIN PRICE_RULE b ON a.MaQuyTac < b.MaQuyTac AND a.MaLoaiVe = b.MaLoaiVe AND a.MaLoaiGhe = b.MaLoaiGhe AND a.DinhDangChieu = b.DinhDangChieu AND a.KhungGio = b.KhungGio AND a.HieuLucTu < b.HieuLucDen AND a.HieuLucDen > b.HieuLucTu)", '0');
ROLLBACK;

-- =====================================================================
-- E. TRIGGER SucChua: SCREENING_ROOM.SucChua luon bang so ghe (dung phong 91, 92 cua rap 1)
-- =====================================================================
START TRANSACTION;
CALL sp_TestDb_Ok('T01','TRIGGER SucChua','INSERT phong 91, tu nhap SucChua = 500',
    "INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong, SucChua) VALUES (1, 91, 'THUONG', 500)");
CALL sp_TestDb_Ok('T02','TRIGGER SucChua','INSERT phong 92, khong ghi SucChua',
    "INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong) VALUES (1, 92, 'IMAX')");
CALL sp_TestDb_Val('T03','TRIGGER SucChua','BEFORE INSERT phong: bo qua gia tri 500, SucChua = 0',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '0|0');
CALL sp_TestDb_Ok('T04','TRIGGER SucChua','INSERT 3 ghe vao phong 91 trong mot cau lenh',
    "INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (1, 91, 'A', 1, 1), (1, 91, 'A', 2, 1), (1, 91, 'A', 3, 1)");
CALL sp_TestDb_Val('T05','TRIGGER SucChua','AFTER INSERT: phong 91 = 3, phong 92 khong doi',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '3|0');
CALL sp_TestDb_Ok('T06','TRIGGER SucChua','INSERT 1 ghe vao phong 92',
    "INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (1, 92, 'B', 1, 1)");
CALL sp_TestDb_Val('T07','TRIGGER SucChua','Hai phong doc lap',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '3|1');
CALL sp_TestDb_Ok('T08','TRIGGER SucChua','INSERT ghe vao ca hai phong trong mot cau lenh',
    "INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (1, 91, 'A', 4, 1), (1, 92, 'B', 2, 1), (1, 92, 'B', 3, 1)");
CALL sp_TestDb_Val('T09','TRIGGER SucChua','Insert nhieu phong cung luc',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '4|3');
CALL sp_TestDb_Ok('T10','TRIGGER SucChua','UPDATE loai ghe (khong doi phong)',
    "UPDATE SEAT SET MaLoaiGhe = 2 WHERE MaRap = 1 AND SoPhong = 91");
CALL sp_TestDb_Val('T11','TRIGGER SucChua','UPDATE khong doi phong: SucChua giu nguyen',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '4|3');
CALL sp_TestDb_Ok('T12','TRIGGER SucChua','UPDATE chuyen 1 ghe tu phong 91 sang 92',
    "UPDATE SEAT SET SoPhong = 92, KyHieuHang = 'Z' WHERE MaRap = 1 AND SoPhong = 91 AND KyHieuHang = 'A' AND SoGhe = 1");
CALL sp_TestDb_Val('T13','TRIGGER SucChua','Chuyen ghe: tinh lai ca phong cu va phong moi',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '3|4');
CALL sp_TestDb_Ok('T14','TRIGGER SucChua','UPDATE chuyen 2 ghe cung luc 92 -> 91',
    "UPDATE SEAT SET SoPhong = 91, KyHieuHang = 'M' WHERE MaRap = 1 AND SoPhong = 92 AND KyHieuHang = 'B' AND SoGhe IN (1, 2)");
CALL sp_TestDb_Val('T15','TRIGGER SucChua','Mass update chuyen phong',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '5|2');
CALL sp_TestDb_Ok('T16','TRIGGER SucChua','UPDATE doi khoa ghe trong cung phong',
    "UPDATE SEAT SET KyHieuHang = 'Q' WHERE MaRap = 1 AND SoPhong = 91 AND KyHieuHang = 'M' AND SoGhe = 1");
CALL sp_TestDb_Val('T17','TRIGGER SucChua','Doi khoa trong phong: SucChua giu nguyen',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '5|2');
CALL sp_TestDb_Ok('T18','TRIGGER SucChua','UPDATE chuyen ghe sang phong cua RAP KHAC (2/1)',
    "UPDATE SEAT SET MaRap = 2, SoPhong = 1, KyHieuHang = 'Z', SoGhe = 99 WHERE MaRap = 1 AND SoPhong = 91 AND KyHieuHang = 'Q' AND SoGhe = 1");
CALL sp_TestDb_Val('T19','TRIGGER SucChua','Chuyen ghe sang rap khac: phong cu giam',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '4|2');
CALL sp_TestDb_Val('T20','TRIGGER SucChua','Chuyen ghe sang rap khac: phong moi (2/1) tang len 25',
    "SET @t_actual = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 2 AND SoPhong = 1)", '25');
CALL sp_TestDb_Ok('T21','TRIGGER SucChua','DELETE 1 ghe',
    "DELETE FROM SEAT WHERE MaRap = 1 AND SoPhong = 91 AND KyHieuHang = 'A' AND SoGhe = 2");
CALL sp_TestDb_Val('T22','TRIGGER SucChua','AFTER DELETE: phong 91 giam 1',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '3|2');
CALL sp_TestDb_Ok('T23','TRIGGER SucChua','DELETE het ghe phong 91, 92 va ghe da chuyen sang 2/1',
    "DELETE FROM SEAT WHERE (MaRap = 1 AND SoPhong IN (91, 92)) OR (MaRap = 2 AND SoPhong = 1 AND KyHieuHang = 'Z' AND SoGhe = 99)");
CALL sp_TestDb_Val('T24','TRIGGER SucChua','Xoa het ghe: ca hai phong ve 0',
    "SET @t_actual = (SELECT CONCAT((SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 91), '|', (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 92)))", '0|0');
CALL sp_TestDb_Val('T25','TRIGGER SucChua','Phong 2/1 tro lai 24',
    "SET @t_actual = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 2 AND SoPhong = 1)", '24');
CALL sp_TestDb_Err('T26','TRIGGER SucChua','INSERT ghe trung khoa bi tu choi',
    "INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (1, 1, 'A', 1, 1)", 1062);
CALL sp_TestDb_Val('T27','TRIGGER SucChua','Ghe bi tu choi khong lam doi SucChua phong 1/1',
    "SET @t_actual = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 1)", '24');
CALL sp_TestDb_Err('T28','TRIGGER SucChua','DELETE ghe dang gan suat chieu bi tu choi (FK)',
    "DELETE FROM SEAT WHERE MaRap = 1 AND SoPhong = 1 AND KyHieuHang = 'A' AND SoGhe = 1", 1451);
CALL sp_TestDb_Val('T29','TRIGGER SucChua','Ghe khong xoa duoc thi SucChua van 24',
    "SET @t_actual = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong = 1)", '24');
CALL sp_TestDb_Ok('T30','TRIGGER SucChua','Xoa 2 phong test',
    "DELETE FROM SCREENING_ROOM WHERE MaRap = 1 AND SoPhong IN (91, 92)");
CALL sp_TestDb_Val('T31','TRIGGER SucChua','Cuoi cung moi phong van bang so ghe thuc',
    "SET @t_actual = (SELECT COUNT(*) FROM SCREENING_ROOM r WHERE r.SucChua <> (SELECT COUNT(*) FROM SEAT s WHERE s.MaRap = r.MaRap AND s.SoPhong = r.SoPhong))", '0');
ROLLBACK;

-- =====================================================================
-- F. PROCEDURE: sp_ThemPhim / sp_SuaPhim / sp_XoaPhim (khong dung giao dich bao quanh; du lieu ZZTC duoc don)
-- =====================================================================
SET @t_mv_a = NULL, @t_mv_d = NULL, @t_mv_r = NULL;
-- --- sp_ThemPhim ---
CALL sp_TestDb_Ok('P01','PROCEDURE','Them phim hop le (2 the loai, 2 dien vien)',
    "CALL sp_ThemPhim('ZZTC Phim A', 120, '2031-03-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'T13', 'SAP_CHIEU', 'Dao dien', JSON_ARRAY(1, 3), JSON_ARRAY('ZZ Actor 1', 'ZZ Actor 2'), @t_mv_a)");
CALL sp_TestDb_Val('P02','PROCEDURE','Tham so OUT p_MaPhim tra dung ma phim moi',
    "SET @t_actual = (SELECT @t_mv_a IS NOT NULL AND @t_mv_a = (SELECT MaPhim FROM MOVIE WHERE TenPhim = 'ZZTC Phim A'))", '1');
CALL sp_TestDb_Val('P03','PROCEDURE','Du lieu phim luu dung',
    "SET @t_actual = (SELECT CONCAT(ThoiLuong, '|', GioiHanDoTuoi, '|', TrangThaiChieu, '|', NgonNgu, '|', DaoDien) FROM MOVIE WHERE MaPhim = @t_mv_a)", '120|T13|SAP_CHIEU|Tieng Viet|Dao dien');
CALL sp_TestDb_Val('P04','PROCEDURE','Luu 2 the loai va 2 dien vien',
    "SET @t_actual = (SELECT CONCAT((SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim = @t_mv_a), '|', (SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim = @t_mv_a)))", '2|2');
CALL sp_TestDb_Ok('P05','PROCEDURE','Them phim: tuoi/trang thai NULL -> mac dinh, dien vien NULL',
    "CALL sp_ThemPhim('ZZTC Phim Default', 90, '2031-04-01', 'Tieng Viet', 'tom tat', NULL, NULL, NULL, NULL, 'Dao dien', '[2]', NULL, @t_mv_d)");
CALL sp_TestDb_Val('P06','PROCEDURE','Mac dinh P, SAP_CHIEU, 0 dien vien',
    "SET @t_actual = (SELECT CONCAT(GioiHanDoTuoi, '|', TrangThaiChieu, '|', (SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim = @t_mv_d)) FROM MOVIE WHERE MaPhim = @t_mv_d)", 'P|SAP_CHIEU|0');
CALL sp_TestDb_Ok('P07','PROCEDURE','Ten phim duoc TRIM',
    "CALL sp_ThemPhim('  ZZTC Phim Trim  ', 90, '2031-05-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)");
CALL sp_TestDb_Val('P08','PROCEDURE','Ten da bi cat khoang trang',
    "SET @t_actual = (SELECT COUNT(*) FROM MOVIE WHERE TenPhim = 'ZZTC Phim Trim')", '1');
CALL sp_TestDb_Msg('P09','PROCEDURE','Trung ten + ngay khoi chieu bi tu choi',
    "CALL sp_ThemPhim('ZZTC Phim A', 100, '2031-03-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'đã tồn tại');
CALL sp_TestDb_Ok('P10','PROCEDURE','Cung ten, khac ngay khoi chieu duoc phep',
    "CALL sp_ThemPhim('ZZTC Phim A', 100, '2031-03-02', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)");
CALL sp_TestDb_Msg('P11','PROCEDURE','Ten phim rong',
    "CALL sp_ThemPhim('', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'Tên phim');
CALL sp_TestDb_Msg('P12','PROCEDURE','Ten phim chi co khoang trang',
    "CALL sp_ThemPhim('   ', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'Tên phim');
CALL sp_TestDb_Msg('P13','PROCEDURE','Ten phim NULL',
    "CALL sp_ThemPhim(NULL, 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'Tên phim');
CALL sp_TestDb_Msg('P14','PROCEDURE','Thoi luong = 0',
    "CALL sp_ThemPhim('ZZTC Bad 1', 0, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'lớn hơn 0');
CALL sp_TestDb_Msg('P15','PROCEDURE','Thoi luong am',
    "CALL sp_ThemPhim('ZZTC Bad 2', -5, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'lớn hơn 0');
CALL sp_TestDb_Msg('P16','PROCEDURE','Thoi luong NULL',
    "CALL sp_ThemPhim('ZZTC Bad 3', NULL, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'lớn hơn 0');
CALL sp_TestDb_Msg('P17','PROCEDURE','Ngay khoi chieu NULL',
    "CALL sp_ThemPhim('ZZTC Bad 4', 90, NULL, 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'Ngày khởi chiếu');
CALL sp_TestDb_Msg('P18','PROCEDURE','Ngon ngu rong',
    "CALL sp_ThemPhim('ZZTC Bad 5', 90, '2031-06-01', '', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'Ngôn ngữ');
CALL sp_TestDb_Msg('P19','PROCEDURE','Ngon ngu NULL',
    "CALL sp_ThemPhim('ZZTC Bad 6', 90, '2031-06-01', NULL, 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'Ngôn ngữ');
CALL sp_TestDb_Msg('P20','PROCEDURE','Gioi han do tuoi sai (T20)',
    "CALL sp_ThemPhim('ZZTC Bad 7', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'T20', 'SAP_CHIEU', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'Giới hạn độ tuổi');
CALL sp_TestDb_Msg('P21','PROCEDURE','Trang thai chieu sai',
    "CALL sp_ThemPhim('ZZTC Bad 8', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'DANG_XEM', 'Dao dien', '[1]', NULL, @t_x)", 1644, 'Trạng thái chiếu');
CALL sp_TestDb_Msg('P22','PROCEDURE','The loai NULL',
    "CALL sp_ThemPhim('ZZTC Bad 9', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', NULL, NULL, @t_x)", 1644, 'ít nhất một thể loại');
CALL sp_TestDb_Msg('P23','PROCEDURE','Danh sach the loai rong []',
    "CALL sp_ThemPhim('ZZTC Bad 10', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[]', NULL, @t_x)", 1644, 'ít nhất một thể loại');
CALL sp_TestDb_Msg('P24','PROCEDURE','Danh sach the loai la object, khong phai mang',
    "CALL sp_ThemPhim('ZZTC Bad 11', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', JSON_OBJECT('a', 1), NULL, @t_x)", 1644, 'ít nhất một thể loại');
CALL sp_TestDb_Msg('P25','PROCEDURE','The loai khong ton tai [999]',
    "CALL sp_ThemPhim('ZZTC Bad 12', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[999]', NULL, @t_x)", 1644, 'bảng GENRE');
CALL sp_TestDb_Msg('P26','PROCEDURE','Co 1 the loai khong ton tai trong [1,999]',
    "CALL sp_ThemPhim('ZZTC Bad 13', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1,999]', NULL, @t_x)", 1644, 'bảng GENRE');
CALL sp_TestDb_Msg('P27','PROCEDURE','Ten dien vien dai 101 ky tu',
    "CALL sp_ThemPhim('ZZTC Bad 14', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', JSON_ARRAY(REPEAT('x', 101)), @t_x)", 1644, 'dài quá 100');
CALL sp_TestDb_Msg('P28','PROCEDURE','Danh sach dien vien khong phai mang',
    "CALL sp_ThemPhim('ZZTC Bad 15', 90, '2031-06-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', JSON_OBJECT('a', 1), @t_x)", 1644, 'mảng JSON');
CALL sp_TestDb_Val('P29','PROCEDURE','Cac loi o tren khong de lai phim nao (rollback/khong ghi)',
    "SET @t_actual = (SELECT COUNT(*) FROM MOVIE WHERE TenPhim LIKE 'ZZTC Bad%')", '0');
CALL sp_TestDb_Ok('P30','PROCEDURE','Ten dien vien dai dung 100 ky tu (bien) duoc chap nhan',
    "CALL sp_ThemPhim('ZZTC Phim Bien', 90, '2031-07-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', JSON_ARRAY(REPEAT('x', 100)), @t_x)");
CALL sp_TestDb_Ok('P31','PROCEDURE','The loai/dien vien trung lap trong danh sach',
    "CALL sp_ThemPhim('ZZTC Phim Dup', 90, '2031-08-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1,1,3]', JSON_ARRAY('ZZ A', 'ZZ A '), @t_x)");
CALL sp_TestDb_Val('P32','PROCEDURE','Trung lap duoc gop: 2 the loai, 1 dien vien',
    "SET @t_actual = (SELECT CONCAT((SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim = @t_x), '|', (SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim = @t_x)))", '2|1');
-- --- sp_SuaPhim ---
CALL sp_TestDb_Ok('P33','PROCEDURE','Sua phim: doi ten, thoi luong, tuoi; the loai thay bang [1]; dien vien giu nguyen (NULL)',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'T16', NULL, 'Dao dien B', '[1]', NULL)");
CALL sp_TestDb_Val('P34','PROCEDURE','Du lieu sau khi sua; TrangThaiChieu NULL -> giu SAP_CHIEU',
    "SET @t_actual = (SELECT CONCAT(TenPhim, '|', ThoiLuong, '|', GioiHanDoTuoi, '|', TrangThaiChieu) FROM MOVIE WHERE MaPhim = @t_mv_a)", 'ZZTC Phim A2|125|T16|SAP_CHIEU');
CALL sp_TestDb_Val('P35','PROCEDURE','The loai bi thay (1), dien vien giu nguyen (2)',
    "SET @t_actual = (SELECT CONCAT((SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim = @t_mv_a), '|', (SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim = @t_mv_a)))", '1|2');
CALL sp_TestDb_Ok('P36','PROCEDURE','Sua: thay dien vien bang danh sach moi, the loai giu nguyen',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'T16', NULL, 'Dao dien B', NULL, JSON_ARRAY('ZZ New'))");
CALL sp_TestDb_Val('P37','PROCEDURE','1 the loai, 1 dien vien moi',
    "SET @t_actual = (SELECT CONCAT((SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim = @t_mv_a), '|', (SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim = @t_mv_a), '|', (SELECT MIN(TenDienVien) FROM MOVIE_ACTOR WHERE MaPhim = @t_mv_a)))", '1|1|ZZ New');
CALL sp_TestDb_Ok('P38','PROCEDURE','Sua: dien vien = [] xoa het dien vien',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'T16', NULL, 'Dao dien B', NULL, JSON_ARRAY())");
CALL sp_TestDb_Val('P39','PROCEDURE','Con 0 dien vien, 1 the loai',
    "SET @t_actual = (SELECT CONCAT((SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim = @t_mv_a), '|', (SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim = @t_mv_a)))", '1|0');
CALL sp_TestDb_Ok('P40','PROCEDURE','Sua: dat ro tuoi P va trang thai DANG_CHIEU',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'DANG_CHIEU', 'Dao dien B', NULL, NULL)");
CALL sp_TestDb_Ok('P41','PROCEDURE','Sua: tuoi/trang thai NULL thi giu gia tri cu',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, NULL, NULL, 'Dao dien B', NULL, NULL)");
CALL sp_TestDb_Val('P42','PROCEDURE','Van la P va DANG_CHIEU',
    "SET @t_actual = (SELECT CONCAT(GioiHanDoTuoi, '|', TrangThaiChieu) FROM MOVIE WHERE MaPhim = @t_mv_a)", 'P|DANG_CHIEU');
CALL sp_TestDb_Ok('P43','PROCEDURE','Sua: giu nguyen ten cua chinh no (khong tu trung)',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, NULL, NULL, 'Dao dien B', NULL, NULL)");
CALL sp_TestDb_Msg('P44','PROCEDURE','Sua phim khong ton tai',
    "CALL sp_SuaPhim(99999999, 'ZZTC Bad', 90, '2031-09-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien B', '[1]', NULL)", 1644, 'Phim không tồn tại');
CALL sp_TestDb_Msg('P45','PROCEDURE','Sua trung ten + ngay voi phim khac',
    "CALL sp_SuaPhim(@t_mv_d, 'ZZTC Phim A2', 90, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien B', NULL, NULL)", 1644, 'phim khác');
CALL sp_TestDb_Msg('P46','PROCEDURE','Sua: ten rong',
    "CALL sp_SuaPhim(@t_mv_a, '', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien B', NULL, NULL)", 1644, 'Tên phim');
CALL sp_TestDb_Msg('P47','PROCEDURE','Sua: thoi luong = 0',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 0, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien B', NULL, NULL)", 1644, 'lớn hơn 0');
CALL sp_TestDb_Msg('P48','PROCEDURE','Sua: ngay khoi chieu NULL',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, NULL, 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien B', NULL, NULL)", 1644, 'Ngày khởi chiếu');
CALL sp_TestDb_Msg('P49','PROCEDURE','Sua: ngon ngu rong',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', '', 'mo ta moi', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien B', NULL, NULL)", 1644, 'Ngôn ngữ');
CALL sp_TestDb_Msg('P50','PROCEDURE','Sua: tuoi sai',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'X', 'SAP_CHIEU', 'Dao dien B', NULL, NULL)", 1644, 'Giới hạn độ tuổi');
CALL sp_TestDb_Msg('P51','PROCEDURE','Sua: trang thai sai',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'X', 'Dao dien B', NULL, NULL)", 1644, 'Trạng thái chiếu');
CALL sp_TestDb_Msg('P52','PROCEDURE','Sua: the loai rong []',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien B', '[]', NULL)", 1644, 'ít nhất một thể loại');
CALL sp_TestDb_Msg('P53','PROCEDURE','Sua: the loai khong ton tai',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien B', '[999]', NULL)", 1644, 'bảng GENRE');
CALL sp_TestDb_Msg('P54','PROCEDURE','Sua: ten dien vien dai 101 ky tu',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien B', NULL, JSON_ARRAY(REPEAT('x', 101)))", 1644, 'dài quá 100');
CALL sp_TestDb_Msg('P55','PROCEDURE','Sua: danh sach dien vien la object',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien B', NULL, JSON_OBJECT('a', 1))", 1644, 'mảng JSON');
CALL sp_TestDb_Val('P56','PROCEDURE','Cac loi sua o tren khong lam doi phim',
    "SET @t_actual = (SELECT CONCAT(TenPhim, '|', ThoiLuong, '|', GioiHanDoTuoi, '|', TrangThaiChieu, '|', (SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim = @t_mv_a)) FROM MOVIE WHERE MaPhim = @t_mv_a)", 'ZZTC Phim A2|125|P|DANG_CHIEU|1');
-- --- Doi thoi luong khi phim con suat MO_BAN (RB1) ---
CALL sp_TestDb_Ok('P57','PROCEDURE','Tao suat MO_BAN cho phim test',
    "INSERT INTO SHOWTIME (GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES ('2031-06-01 10:00:00', '2D', 'MO_BAN', @t_mv_a, 1, 1, 1)");
CALL sp_TestDb_Msg('P58','PROCEDURE','Doi thoi luong khi con suat MO_BAN bi tu choi',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 130, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, NULL, NULL, 'Dao dien B', NULL, NULL)", 1644, 'đang mở bán');
CALL sp_TestDb_Val('P59','PROCEDURE','Thoi luong van la 125',
    "SET @t_actual = (SELECT ThoiLuong FROM MOVIE WHERE MaPhim = @t_mv_a)", '125');
CALL sp_TestDb_Ok('P60','PROCEDURE','Van sua duoc truong khac khi giu nguyen thoi luong',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 125, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, NULL, NULL, 'Dao dien B', NULL, NULL)");
CALL sp_TestDb_Ok('P61','PROCEDURE','Doi suat sang DA_CHIEU',
    "UPDATE SHOWTIME SET TrangThai = 'DA_CHIEU' WHERE MaPhim = @t_mv_a");
CALL sp_TestDb_Ok('P62','PROCEDURE','Het suat MO_BAN thi duoc doi thoi luong',
    "CALL sp_SuaPhim(@t_mv_a, 'ZZTC Phim A2', 130, '2031-03-01', 'Tieng Viet', 'mo ta moi', NULL, NULL, NULL, NULL, 'Dao dien B', NULL, NULL)");
CALL sp_TestDb_Val('P63','PROCEDURE','Thoi luong da thanh 130',
    "SET @t_actual = (SELECT ThoiLuong FROM MOVIE WHERE MaPhim = @t_mv_a)", '130');
-- --- sp_XoaPhim ---
CALL sp_TestDb_Msg('P64','PROCEDURE','Xoa phim khong ton tai',
    "CALL sp_XoaPhim(99999999)", 1644, 'Phim không tồn tại');
CALL sp_TestDb_Msg('P65','PROCEDURE','Xoa phim co suat DA_CHIEU bi tu choi',
    "CALL sp_XoaPhim(@t_mv_a)", 1644, 'suất chiếu');
CALL sp_TestDb_Ok('P66','PROCEDURE','Doi suat sang HUY',
    "UPDATE SHOWTIME SET TrangThai = 'HUY' WHERE MaPhim = @t_mv_a");
CALL sp_TestDb_Msg('P67','PROCEDURE','Suat da HUY van chan xoa phim',
    "CALL sp_XoaPhim(@t_mv_a)", 1644, 'suất chiếu');
CALL sp_TestDb_Msg('P68','PROCEDURE','Xoa phim mau co suat chieu (phim 4)',
    "CALL sp_XoaPhim(4)", 1644, 'suất chiếu');
CALL sp_TestDb_Val('P69','PROCEDURE','Phim 4 va the loai con nguyen',
    "SET @t_actual = (SELECT CONCAT((SELECT COUNT(*) FROM MOVIE WHERE MaPhim = 4), '|', (SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim = 4)))", '1|2');
CALL sp_TestDb_Ok('P70','PROCEDURE','Tao phim chua co suat chieu de thu review',
    "CALL sp_ThemPhim('ZZTC Phim Review', 95, '2031-10-01', 'Tieng Viet', 'tom tat', NULL, NULL, 'P', 'SAP_CHIEU', 'Dao dien', '[1]', JSON_ARRAY('ZZ R1'), @t_mv_r)");
CALL sp_TestDb_Ok('P71','PROCEDURE','Gan review cho phim do',
    "INSERT INTO REVIEW (MaTKKhachHang, MaPhim, SoSao, BinhLuan) VALUES (19, @t_mv_r, 5, 'ZZTC review')");
CALL sp_TestDb_Msg('P72','PROCEDURE','Xoa phim da co review bi tu choi (khong de CASCADE xoa am tham)',
    "CALL sp_XoaPhim(@t_mv_r)", 1644, 'đánh giá');
CALL sp_TestDb_Val('P73','PROCEDURE','Phim va review van con',
    "SET @t_actual = (SELECT CONCAT((SELECT COUNT(*) FROM MOVIE WHERE MaPhim = @t_mv_r), '|', (SELECT COUNT(*) FROM REVIEW WHERE MaPhim = @t_mv_r)))", '1|1');
CALL sp_TestDb_Ok('P74','PROCEDURE','Go review',
    "DELETE FROM REVIEW WHERE MaTKKhachHang = 19 AND MaPhim = @t_mv_r");
CALL sp_TestDb_Ok('P75','PROCEDURE','Xoa phim sau khi go review',
    "CALL sp_XoaPhim(@t_mv_r)");
CALL sp_TestDb_Val('P76','PROCEDURE','Phim, the loai, dien vien deu bi xoa',
    "SET @t_actual = (SELECT CONCAT((SELECT COUNT(*) FROM MOVIE WHERE MaPhim = @t_mv_r), '|', (SELECT COUNT(*) FROM MOVIE_GENRE WHERE MaPhim = @t_mv_r), '|', (SELECT COUNT(*) FROM MOVIE_ACTOR WHERE MaPhim = @t_mv_r)))", '0|0|0');
CALL sp_TestDb_Ok('P77','PROCEDURE','Xoa phim Default (chua phat sinh gi)',
    "CALL sp_XoaPhim(@t_mv_d)");
CALL sp_TestDb_Val('P78','PROCEDURE','Phim Default da bi xoa',
    "SET @t_actual = (SELECT COUNT(*) FROM MOVIE WHERE MaPhim = @t_mv_d)", '0');
-- --- Don dep du lieu ZZTC ---
CALL sp_TestDb_Ok('P79','PROCEDURE','Don suat chieu test',
    "DELETE FROM SHOWTIME WHERE MaPhim IN (SELECT MaPhim FROM MOVIE WHERE TenPhim LIKE 'ZZTC%')");
CALL sp_TestDb_Ok('P80','PROCEDURE','Don phim test (the loai, dien vien, review CASCADE)',
    "DELETE FROM MOVIE WHERE TenPhim LIKE 'ZZTC%'");
CALL sp_TestDb_Val('P81','PROCEDURE','Khong con phim ZZTC',
    "SET @t_actual = (SELECT COUNT(*) FROM MOVIE WHERE TenPhim LIKE 'ZZTC%')", '0');
CALL sp_TestDb_Val('P82','PROCEDURE','8 phim mau van con nguyen',
    "SET @t_actual = (SELECT COUNT(*) FROM MOVIE WHERE MaPhim BETWEEN 1 AND 8)", '8');

-- =====================================================================
-- G. FUNCTION: fn_GiaVeApDung (chi tiet hon xem tests/price_rule.sql)
-- =====================================================================
START TRANSACTION;
-- --- Gia theo du lieu mau ---
CALL sp_TestDb_Val('F01','FUNCTION','Gia suat 1, loai ghe 2, loai ve 1: IMAX 19:00, ghe VIP, nguoi lon',
    "SET @t_actual = (SELECT fn_GiaVeApDung(1, 2, 1))", '200000');
CALL sp_TestDb_Val('F02','FUNCTION','Gia suat 1, loai ghe 1, loai ve 1: IMAX 19:00, ghe thuong, nguoi lon',
    "SET @t_actual = (SELECT fn_GiaVeApDung(1, 1, 1))", '180000');
CALL sp_TestDb_Val('F03','FUNCTION','Gia suat 2, loai ghe 1, loai ve 1: 2D 18:00 (dau khung TOI), ghe thuong, nguoi lon',
    "SET @t_actual = (SELECT fn_GiaVeApDung(2, 1, 1))", '95000');
CALL sp_TestDb_Val('F04','FUNCTION','Gia suat 2, loai ghe 1, loai ve 2: 2D toi, ghe thuong, hoc sinh - sinh vien',
    "SET @t_actual = (SELECT fn_GiaVeApDung(2, 1, 2))", '75000');
CALL sp_TestDb_Val('F05','FUNCTION','Gia suat 2, loai ghe 3, loai ve 1: 2D toi, ghe doi',
    "SET @t_actual = (SELECT fn_GiaVeApDung(2, 3, 1))", '220000');
CALL sp_TestDb_Val('F06','FUNCTION','Gia suat 3, loai ghe 1, loai ve 1: 4DX toi, ghe thuong',
    "SET @t_actual = (SELECT fn_GiaVeApDung(3, 1, 1))", '190000');
CALL sp_TestDb_Val('F07','FUNCTION','Gia suat 3, loai ghe 2, loai ve 1: 4DX toi, ghe VIP',
    "SET @t_actual = (SELECT fn_GiaVeApDung(3, 2, 1))", '210000');
CALL sp_TestDb_Val('F08','FUNCTION','Gia suat 4, loai ghe 1, loai ve 1: 2D 09:30 (SANG), nguoi lon',
    "SET @t_actual = (SELECT fn_GiaVeApDung(4, 1, 1))", '70000');
CALL sp_TestDb_Val('F09','FUNCTION','Gia suat 4, loai ghe 1, loai ve 3: 2D sang, tre em',
    "SET @t_actual = (SELECT fn_GiaVeApDung(4, 1, 3))", '55000');
CALL sp_TestDb_Val('F10','FUNCTION','Gia suat 5, loai ghe 1, loai ve 1: 2D 12:30 (CHIEU), nguoi lon',
    "SET @t_actual = (SELECT fn_GiaVeApDung(5, 1, 1))", '80000');
CALL sp_TestDb_Val('F11','FUNCTION','Gia suat 6, loai ghe 2, loai ve 1: IMAX VIP',
    "SET @t_actual = (SELECT fn_GiaVeApDung(6, 2, 1))", '200000');
CALL sp_TestDb_Val('F12','FUNCTION','Gia suat 7, loai ghe 1, loai ve 1: 3D 18:30',
    "SET @t_actual = (SELECT fn_GiaVeApDung(7, 1, 1))", '120000');
CALL sp_TestDb_Val('F13','FUNCTION','Gia suat 8, loai ghe 1, loai ve 1: 2D 20:00',
    "SET @t_actual = (SELECT fn_GiaVeApDung(8, 1, 1))", '95000');
CALL sp_TestDb_Msg('F14','FUNCTION','Suat 4 (SANG), ghe VIP: khong co quy tac',
    "SET @t_actual = fn_GiaVeApDung(4, 2, 1)", 1644, 'Khong co quy tac');
CALL sp_TestDb_Msg('F15','FUNCTION','Suat 6 (IMAX), ghe doi: khong co quy tac',
    "SET @t_actual = fn_GiaVeApDung(6, 3, 1)", 1644, 'Khong co quy tac');
CALL sp_TestDb_Msg('F16','FUNCTION','Suat 8, ghe VIP, hoc sinh: khong co quy tac',
    "SET @t_actual = fn_GiaVeApDung(8, 2, 2)", 1644, 'Khong co quy tac');
-- --- Tham so khong hop le ---
CALL sp_TestDb_Msg('F17','FUNCTION','Tham so khong hop le: MaSuatChieu NULL',
    "SET @t_actual = fn_GiaVeApDung(NULL, 1, 1)", 1644, 'so nguyen duong');
CALL sp_TestDb_Msg('F18','FUNCTION','Tham so khong hop le: MaLoaiGhe NULL',
    "SET @t_actual = fn_GiaVeApDung(1, NULL, 1)", 1644, 'so nguyen duong');
CALL sp_TestDb_Msg('F19','FUNCTION','Tham so khong hop le: MaLoaiVe NULL',
    "SET @t_actual = fn_GiaVeApDung(1, 1, NULL)", 1644, 'so nguyen duong');
CALL sp_TestDb_Msg('F20','FUNCTION','Tham so khong hop le: MaSuatChieu = 0',
    "SET @t_actual = fn_GiaVeApDung(0, 1, 1)", 1644, 'so nguyen duong');
CALL sp_TestDb_Msg('F21','FUNCTION','Tham so khong hop le: MaLoaiGhe = 0',
    "SET @t_actual = fn_GiaVeApDung(1, 0, 1)", 1644, 'so nguyen duong');
CALL sp_TestDb_Msg('F22','FUNCTION','Tham so khong hop le: MaLoaiVe = 0',
    "SET @t_actual = fn_GiaVeApDung(1, 1, 0)", 1644, 'so nguyen duong');
CALL sp_TestDb_Msg('F23','FUNCTION','Tham so khong hop le: MaSuatChieu am',
    "SET @t_actual = fn_GiaVeApDung(-1, 1, 1)", 1644, 'so nguyen duong');
CALL sp_TestDb_Msg('F24','FUNCTION','Tham so khong hop le: MaLoaiGhe am',
    "SET @t_actual = fn_GiaVeApDung(1, -1, 1)", 1644, 'so nguyen duong');
CALL sp_TestDb_Msg('F25','FUNCTION','Tham so khong hop le: MaLoaiVe am',
    "SET @t_actual = fn_GiaVeApDung(1, 1, -1)", 1644, 'so nguyen duong');
CALL sp_TestDb_Msg('F26','FUNCTION','Suat chieu khong ton tai',
    "SET @t_actual = fn_GiaVeApDung(999999, 1, 1)", 1644, 'Suat chieu khong ton tai');
CALL sp_TestDb_Msg('F27','FUNCTION','Loai ghe khong ton tai',
    "SET @t_actual = fn_GiaVeApDung(1, 999999, 1)", 1644, 'Loai ghe khong ton tai');
CALL sp_TestDb_Msg('F28','FUNCTION','Loai ve khong ton tai',
    "SET @t_actual = fn_GiaVeApDung(1, 1, 999999)", 1644, 'Loai ve khong ton tai');
-- --- Bien khung gio va hieu luc (doi gio bat dau cua mot suat test) ---
CALL sp_TestDb_Ok('F29','FUNCTION','Tao suat 2D phong 1/1 de thu moc gio',
    "INSERT INTO SHOWTIME (GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES ('2026-11-15 00:00:00', '2D', 'MO_BAN', 8, 1, 1, 1)");
SET @t_stx = (SELECT MAX(MaSuatChieu) FROM SHOWTIME);
CALL sp_TestDb_Ok('F30','FUNCTION','Doi gio suat test thanh 2026-11-15 00:00:00',
    "UPDATE SHOWTIME SET GioBatDau = '2026-11-15 00:00:00' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Val('F31','FUNCTION','Khung SANG bat dau 00:00:00',
    "SET @t_actual = (SELECT fn_GiaVeApDung(@t_stx, 1, 1))", '70000');
CALL sp_TestDb_Ok('F32','FUNCTION','Doi gio suat test thanh 2026-11-15 11:59:59',
    "UPDATE SHOWTIME SET GioBatDau = '2026-11-15 11:59:59' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Val('F33','FUNCTION','Khung SANG ket thuc 11:59:59',
    "SET @t_actual = (SELECT fn_GiaVeApDung(@t_stx, 1, 1))", '70000');
CALL sp_TestDb_Ok('F34','FUNCTION','Doi gio suat test thanh 2026-11-15 12:00:00',
    "UPDATE SHOWTIME SET GioBatDau = '2026-11-15 12:00:00' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Val('F35','FUNCTION','Khung CHIEU bat dau 12:00:00',
    "SET @t_actual = (SELECT fn_GiaVeApDung(@t_stx, 1, 1))", '80000');
CALL sp_TestDb_Ok('F36','FUNCTION','Doi gio suat test thanh 2026-11-15 17:59:59',
    "UPDATE SHOWTIME SET GioBatDau = '2026-11-15 17:59:59' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Val('F37','FUNCTION','Khung CHIEU ket thuc 17:59:59',
    "SET @t_actual = (SELECT fn_GiaVeApDung(@t_stx, 1, 1))", '80000');
CALL sp_TestDb_Ok('F38','FUNCTION','Doi gio suat test thanh 2026-11-15 18:00:00',
    "UPDATE SHOWTIME SET GioBatDau = '2026-11-15 18:00:00' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Val('F39','FUNCTION','Khung TOI bat dau 18:00:00',
    "SET @t_actual = (SELECT fn_GiaVeApDung(@t_stx, 1, 1))", '95000');
CALL sp_TestDb_Ok('F40','FUNCTION','Doi gio suat test thanh 2026-11-15 23:59:59',
    "UPDATE SHOWTIME SET GioBatDau = '2026-11-15 23:59:59' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Val('F41','FUNCTION','Khung TOI ket thuc 23:59:59',
    "SET @t_actual = (SELECT fn_GiaVeApDung(@t_stx, 1, 1))", '95000');
CALL sp_TestDb_Ok('F42','FUNCTION','Doi gio suat test thanh 2025-12-31 23:59:59',
    "UPDATE SHOWTIME SET GioBatDau = '2025-12-31 23:59:59' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Val('F43','FUNCTION','Mot giay truoc 2026: lay quy tac cu (hieu luc lich su)',
    "SET @t_actual = (SELECT fn_GiaVeApDung(@t_stx, 1, 1))", '90000');
CALL sp_TestDb_Ok('F44','FUNCTION','Doi gio suat test thanh 2026-01-01 18:00:00',
    "UPDATE SHOWTIME SET GioBatDau = '2026-01-01 18:00:00' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Val('F45','FUNCTION','Tu 2026: lay quy tac moi',
    "SET @t_actual = (SELECT fn_GiaVeApDung(@t_stx, 1, 1))", '95000');
CALL sp_TestDb_Ok('F46','FUNCTION','Doi gio suat test thanh 2026-01-01 00:00:00',
    "UPDATE SHOWTIME SET GioBatDau = '2026-01-01 00:00:00' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Val('F47','FUNCTION','Dung HieuLucTu (bao gom dau) cua quy tac SANG',
    "SET @t_actual = (SELECT fn_GiaVeApDung(@t_stx, 1, 1))", '70000');
CALL sp_TestDb_Ok('F48','FUNCTION','Doi gio suat test thanh 2026-12-31 23:59:59',
    "UPDATE SHOWTIME SET GioBatDau = '2026-12-31 23:59:59' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Val('F49','FUNCTION','Mot giay truoc HieuLucDen 2027-01-01',
    "SET @t_actual = (SELECT fn_GiaVeApDung(@t_stx, 1, 1))", '95000');
CALL sp_TestDb_Ok('F50','FUNCTION','Doi gio suat test thanh dung HieuLucDen (2027-01-01 00:00:00)',
    "UPDATE SHOWTIME SET GioBatDau = '2027-01-01 00:00:00' WHERE MaSuatChieu = @t_stx");
CALL sp_TestDb_Msg('F51','FUNCTION','Dung HieuLucDen: khoang nua mo, khong con quy tac',
    "SET @t_actual = fn_GiaVeApDung(@t_stx, 1, 1)", 1644, 'Khong co quy tac');
ROLLBACK;
-- --- Du lieu loi: hai quy tac cung khop (RB15 bi pha) -> function bao loi mo ho ---
CREATE TEMPORARY TABLE PRICE_RULE AS SELECT * FROM PRICE_RULE;
INSERT INTO PRICE_RULE (MaQuyTac, DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES (-1, '2D', 'TOI', '2026-01-01', '2027-01-01', 99000, 1, 1);
CALL sp_TestDb_Msg('F52','FUNCTION','Hai quy tac cung khop: bao loi thay vi lay bua mot gia',
    "SET @t_actual = fn_GiaVeApDung(8, 1, 1)", 1644, 'Co nhieu quy tac');
DROP TEMPORARY TABLE PRICE_RULE;
CALL sp_TestDb_Val('F53','FUNCTION','Sau khi bo bang tam, function lai doc gia that',
    "SET @t_actual = (SELECT fn_GiaVeApDung(8, 1, 1))", '95000');

-- =====================================================================
-- KET QUA
-- =====================================================================
-- Du lieu mau phai con nguyen sau toan bo bo test.
DELETE FROM SHOWTIME WHERE MaPhim IN (SELECT MaPhim FROM MOVIE WHERE TenPhim LIKE 'ZZTC%');
DELETE FROM MOVIE WHERE TenPhim LIKE 'ZZTC%';

DROP PROCEDURE IF EXISTS sp_TestDb_Case;
DROP PROCEDURE IF EXISTS sp_TestDb_Ok;
DROP PROCEDURE IF EXISTS sp_TestDb_Val;
DROP PROCEDURE IF EXISTS sp_TestDb_Err;
DROP PROCEDURE IF EXISTS sp_TestDb_Msg;

-- In bang ket qua; dung voi ERROR 1644 neu con ca FAIL.
CALL sp_TestDb_Finish();

DROP PROCEDURE IF EXISTS sp_TestDb_Finish;
DROP TEMPORARY TABLE IF EXISTS tmp_test_results;

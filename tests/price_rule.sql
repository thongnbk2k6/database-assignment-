-- Chạy trong MỘT kết nối mới, sau seed và sql/05..., sql/06...:
-- docker compose exec -T mysql mysql -uroot -proot --table < tests/price_rule.sql
-- Không dùng --force: lỗi ngoài dự kiến phải dừng script.
-- DML thử được ROLLBACK. AUTO_INCREMENT có thể để lại khoảng trống sau test.
-- Bảng kết quả MEMORY giữ được kết quả qua ROLLBACK, chỉ tồn tại trong phiên.

USE cgv_db;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_TestPriceRule_Case;
DROP PROCEDURE IF EXISTS sp_TestPriceRule_Run;
DROP TEMPORARY TABLE IF EXISTS PriceRule_TestResults;
CREATE TEMPORARY TABLE PriceRule_TestResults (
    ID       INT AUTO_INCREMENT PRIMARY KEY,
    TestCase VARCHAR(180) NOT NULL,
    Expected VARCHAR(255) NOT NULL,
    Actual   VARCHAR(512) NOT NULL,
    Result   VARCHAR(4) NOT NULL
) ENGINE = MEMORY;

DELIMITER $$

-- p_SQL: DML, hoặc SET @cgv_test_actual = biểu_thức để kiểm tra giá/trạng thái.
-- p_Errno = 0: thành công; p_Value khác NULL: còn phải bằng kết quả mong đợi.
-- p_Errno > 0: phải đúng mã lỗi VÀ chứa thông báo p_Message.
CREATE PROCEDURE sp_TestPriceRule_Case (
    IN p_Name VARCHAR(180),
    IN p_SQL TEXT,
    IN p_Value DECIMAL(20,0),
    IN p_Errno INT,
    IN p_Message VARCHAR(200)
)
BEGIN
    DECLARE v_Errno INT DEFAULT 0;
    DECLARE v_State CHAR(5) DEFAULT '00000';
    DECLARE v_Message VARCHAR(512) DEFAULT '';
    DECLARE v_Pass BOOLEAN;

    SET @cgv_test_actual = NULL;
    SET @cgv_test_sql = p_SQL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLEXCEPTION
            GET DIAGNOSTICS CONDITION 1
                v_Errno = MYSQL_ERRNO,
                v_State = RETURNED_SQLSTATE,
                v_Message = MESSAGE_TEXT;

        PREPARE cgv_price_test_stmt FROM @cgv_test_sql;
        IF v_Errno = 0 THEN
            EXECUTE cgv_price_test_stmt;
            DEALLOCATE PREPARE cgv_price_test_stmt;
        END IF;
    END;

    IF p_Errno = 0 THEN
        SET v_Pass = v_Errno = 0
            AND (p_Value IS NULL OR (@cgv_test_actual <=> p_Value));
    ELSE
        SET v_Pass = v_Errno = p_Errno
            AND (p_Errno <> 1644 OR v_State = '45000')
            AND (p_Message IS NULL OR LOCATE(p_Message, v_Message) > 0);
    END IF;

    INSERT INTO PriceRule_TestResults (TestCase, Expected, Actual, Result)
    VALUES (
        p_Name,
        IF(p_Errno = 0,
           IF(p_Value IS NULL, 'Thanh cong', CONCAT('Gia tri = ', p_Value)),
           CONCAT('ERROR ', p_Errno, ': ', COALESCE(p_Message, ''))),
        IF(v_Errno = 0,
           IF(@cgv_test_actual IS NULL, 'Thanh cong', CONCAT('Gia tri = ', @cgv_test_actual)),
           CONCAT('ERROR ', v_Errno, ' [', v_State, ']: ', v_Message)),
        IF(v_Pass, 'PASS', 'FAIL')
    );
END$$

CREATE PROCEDURE sp_TestPriceRule_Run ()
BEGIN
    DECLARE v_PriceCount INT;
    DECLARE v_SeatTypeCount INT;
    DECLARE v_TicketTypeCount INT;
    DECLARE v_PriceSum DECIMAL(20,0);
    DECLARE v_ShowtimeTime DATETIME;
    DECLARE v_Failures INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        -- Chỉ xóa bảng TẠM dùng test mơ hồ, không xóa bảng PRICE_RULE thật.
        DROP TEMPORARY TABLE IF EXISTS PRICE_RULE;
        RESIGNAL;
    END;

    SELECT COUNT(*), COALESCE(SUM(MucGia), 0)
      INTO v_PriceCount, v_PriceSum FROM PRICE_RULE;
    SELECT COUNT(*) INTO v_SeatTypeCount FROM SEAT_TYPE;
    SELECT COUNT(*) INTO v_TicketTypeCount FROM TICKET_TYPE;
    SELECT GioBatDau INTO v_ShowtimeTime FROM SHOWTIME WHERE MaSuatChieu = 8;

    START TRANSACTION;

    -- Hai loại riêng để ca trigger độc lập với các khoảng giá trong seed.
    -- TenLoaiGhe chỉ dài 30 ký tự: tiền tố 5 + 24 ký tự UUID = 29.
    INSERT INTO SEAT_TYPE (TenLoaiGhe) VALUES (CONCAT('Test-', LEFT(UUID(), 24)));
    SET @cgv_test_seat = LAST_INSERT_ID();
    INSERT INTO TICKET_TYPE (TenLoaiVe) VALUES (CONCAT('Test-', LEFT(UUID(), 24)));
    SET @cgv_test_ticket = LAST_INSERT_ID();
    SET @cgv_missing_showtime = (SELECT MAX(MaSuatChieu) + 1 FROM SHOWTIME);
    SET @cgv_missing_seat = (SELECT MAX(MaLoaiGhe) + 1 FROM SEAT_TYPE);
    SET @cgv_missing_ticket = (SELECT MAX(MaLoaiVe) + 1 FROM TICKET_TYPE);

    CALL sp_TestPriceRule_Case('T01 INSERT hop le',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-01'',''2030-02-01'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 0, NULL);
    SELECT MAX(MaQuyTac) INTO @cgv_rule_main FROM PRICE_RULE
     WHERE MaLoaiGhe = @cgv_test_seat AND MaLoaiVe = @cgv_test_ticket;

    CALL sp_TestPriceRule_Case('T02 Trung hoan toan, cung gia',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-01'',''2030-02-01'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T03 Giao nhau ben trai',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2029-12-15'',''2030-01-15'',120000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T04 Giao nhau ben phai',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-15'',''2030-02-15'',120000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T05 Khoang moi nam trong khoang cu',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-10'',''2030-01-20'',120000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T06 Khoang moi bao khoang cu',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2029-12-01'',''2030-03-01'',120000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T07 Tiep giap truoc',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2029-12-01'',''2030-01-01'',90000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T08 Tiep giap sau',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-02-01'',''2030-03-01'',110000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T09 Trung thoi gian, khac loai ghe',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-01'',''2030-02-01'',100000,1,@cgv_test_ticket)',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T10 Trung thoi gian, khac loai ve',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-01'',''2030-02-01'',100000,@cgv_test_seat,1)',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T11 Trung thoi gian, khac dinh dang',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''3D'',''TOI'',''2030-01-01'',''2030-02-01'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T12 Trung thoi gian, khac khung gio',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''CHIEU'',''2030-01-01'',''2030-02-01'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 0, NULL);

    CALL sp_TestPriceRule_Case('T13 UPDATE khoang gay trung',
        'UPDATE PRICE_RULE SET HieuLucDen = ''2030-02-15'' WHERE MaQuyTac = @cgv_rule_main',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T14 UPDATE loai ghe gay trung',
        'UPDATE PRICE_RULE SET MaLoaiGhe = 1 WHERE MaQuyTac = @cgv_rule_main',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T15 UPDATE loai ve gay trung',
        'UPDATE PRICE_RULE SET MaLoaiVe = 1 WHERE MaQuyTac = @cgv_rule_main',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T16 UPDATE dinh dang gay trung',
        'UPDATE PRICE_RULE SET DinhDangChieu = ''3D'' WHERE MaQuyTac = @cgv_rule_main',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T17 UPDATE khung gio gay trung',
        'UPDATE PRICE_RULE SET KhungGio = ''CHIEU'' WHERE MaQuyTac = @cgv_rule_main',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T18 UPDATE gia, khong tu xung dot',
        'UPDATE PRICE_RULE SET MucGia = 105000 WHERE MaQuyTac = @cgv_rule_main',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T19 UPDATE giu nguyen du lieu',
        'UPDATE PRICE_RULE SET HieuLucTu = HieuLucTu WHERE MaQuyTac = @cgv_rule_main',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T20 UPDATE khoang khong trung',
        'UPDATE PRICE_RULE SET HieuLucDen = ''2030-01-31'' WHERE MaQuyTac = @cgv_rule_main',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T21 Kiem tra dong sau cac UPDATE',
        'SET @cgv_test_actual = (SELECT COUNT(*) FROM PRICE_RULE WHERE MaQuyTac = @cgv_rule_main AND MucGia = 105000 AND HieuLucDen = ''2030-01-31'' AND MaLoaiGhe = @cgv_test_seat AND MaLoaiVe = @cgv_test_ticket AND DinhDangChieu = ''2D'' AND KhungGio = ''TOI'')',
        1, 0, NULL);

    CALL sp_TestPriceRule_Case('T22 INSERT khoang rong: CHECK',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-15'',''2030-01-15'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 3819, 'chk_price_hieuluc');
    CALL sp_TestPriceRule_Case('T23 INSERT khoang nguoc: CHECK',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-20'',''2030-01-10'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 3819, 'chk_price_hieuluc');
    CALL sp_TestPriceRule_Case('T24 INSERT bat dau NULL: NOT NULL',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',NULL,''2030-01-20'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1048, 'HieuLucTu');
    CALL sp_TestPriceRule_Case('T25 INSERT ket thuc NULL: NOT NULL',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-10'',NULL,100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1048, 'HieuLucDen');
    CALL sp_TestPriceRule_Case('T26 UPDATE khoang rong: CHECK',
        'UPDATE PRICE_RULE SET HieuLucDen = HieuLucTu WHERE MaQuyTac = @cgv_rule_main',
        NULL, 3819, 'chk_price_hieuluc');
    CALL sp_TestPriceRule_Case('T27 UPDATE khoang nguoc: CHECK',
        'UPDATE PRICE_RULE SET HieuLucDen = ''2029-12-31'' WHERE MaQuyTac = @cgv_rule_main',
        NULL, 3819, 'chk_price_hieuluc');

    -- Hồi quy: khoảng sai do CHECK chk_price_hieuluc từ chối (3819), trigger không báo nhầm là chồng lấn.
    -- Thử cả phạm vi không có giá cũ, đổi đầu, và đổi đồng thời hai mốc.
    CALL sp_TestPriceRule_Case('T50 INSERT dau bang cuoi ngoai khoang gia cu',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2044-01-15'',''2044-01-15'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 3819, 'chk_price_hieuluc');
    CALL sp_TestPriceRule_Case('T51 INSERT khoang nguoc ngoai khoang gia cu',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2044-01-20'',''2044-01-10'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 3819, 'chk_price_hieuluc');
    CALL sp_TestPriceRule_Case('T52 UPDATE dau bang cuoi bang cach doi dau',
        'UPDATE PRICE_RULE SET HieuLucTu=HieuLucDen WHERE MaQuyTac=@cgv_rule_main',
        NULL, 3819, 'chk_price_hieuluc');
    CALL sp_TestPriceRule_Case('T53 UPDATE ca hai moc thanh bang nhau',
        'UPDATE PRICE_RULE SET HieuLucTu=''2044-01-15'',HieuLucDen=''2044-01-15'' WHERE MaQuyTac=@cgv_rule_main',
        NULL, 3819, 'chk_price_hieuluc');
    CALL sp_TestPriceRule_Case('T54 Khong luu khoang rong hoac nguoc',
        'SET @cgv_test_actual=(SELECT COUNT(*) FROM PRICE_RULE WHERE MaLoaiGhe=@cgv_test_seat AND MaLoaiVe=@cgv_test_ticket AND HieuLucTu >= HieuLucDen)',
        0, 0, NULL);

    CALL sp_TestPriceRule_Case('T28 INSERT nhieu dong, mot dong trung',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-05-01'',''2030-06-01'',100000,@cgv_test_seat,@cgv_test_ticket),(''2D'',''TOI'',''2030-01-10'',''2030-01-20'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T29 INSERT bi tu choi khong de lai dong',
        'SET @cgv_test_actual = (SELECT COUNT(*) FROM PRICE_RULE WHERE MaLoaiGhe = @cgv_test_seat AND MaLoaiVe = @cgv_test_ticket AND HieuLucTu = ''2030-05-01'')',
        0, 0, NULL);

    -- Bổ sung review RB15: NULL khi UPDATE, đổi PK, độ chính xác một giây,
    -- và tính nguyên tử của statement có nhiều dòng.
    CALL sp_TestPriceRule_Case('T32 UPDATE bat dau NULL',
        'UPDATE PRICE_RULE SET HieuLucTu=NULL WHERE MaQuyTac=@cgv_rule_main',
        NULL, 1048, 'HieuLucTu');
    CALL sp_TestPriceRule_Case('T33 UPDATE ket thuc NULL',
        'UPDATE PRICE_RULE SET HieuLucDen=NULL WHERE MaQuyTac=@cgv_rule_main',
        NULL, 1048, 'HieuLucDen');
    CALL sp_TestPriceRule_Case('T34 Doi PK khong tu xung dot',
        'UPDATE PRICE_RULE SET MaQuyTac=-@cgv_rule_main WHERE MaQuyTac=@cgv_rule_main',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T35 Doi PK da luu dung dong',
        'SET @cgv_test_actual=(SELECT COUNT(*) FROM PRICE_RULE WHERE MaQuyTac=-@cgv_rule_main AND MucGia=105000)',
        1, 0, NULL);
    CALL sp_TestPriceRule_Case('T36 Khoi phuc PK',
        'UPDATE PRICE_RULE SET MaQuyTac=@cgv_rule_main WHERE MaQuyTac=-@cgv_rule_main',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T37 Doi PK va khoang gay trung',
        'UPDATE PRICE_RULE SET MaQuyTac=-@cgv_rule_main,HieuLucDen=''2030-02-15'' WHERE MaQuyTac=@cgv_rule_main',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T38 UPDATE loi giu PK va khoang cu',
        'SET @cgv_test_actual=(SELECT COUNT(*) FROM PRICE_RULE WHERE MaQuyTac=@cgv_rule_main AND HieuLucDen=''2030-01-31'')',
        1, 0, NULL);
    CALL sp_TestPriceRule_Case('T39 Giao nhau chi mot giay',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-30 23:59:59'',''2030-01-31 00:00:01'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T40 Khoang cach mot giay duoc phep',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-31 00:00:01'',''2030-01-31 00:00:02'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T41 Hai dong moi tu chong lan',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2040-01-01'',''2040-03-01'',100000,@cgv_test_seat,@cgv_test_ticket),(''2D'',''TOI'',''2040-02-01'',''2040-04-01'',110000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T42 INSERT loi rollback ca hai dong moi',
        'SET @cgv_test_actual=(SELECT COUNT(*) FROM PRICE_RULE WHERE MaLoaiGhe=@cgv_test_seat AND MaLoaiVe=@cgv_test_ticket AND HieuLucTu >= ''2040-01-01'')',
        0, 0, NULL);

    INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES
    ('2D','TOI','2041-01-01','2041-02-01',100000,@cgv_test_seat,@cgv_test_ticket),
    ('2D','TOI','2041-03-01','2041-04-01',110000,@cgv_test_seat,@cgv_test_ticket);
    CALL sp_TestPriceRule_Case('T43 UPDATE nhieu dong tu tao chong lan',
        'UPDATE PRICE_RULE SET HieuLucTu=''2041-05-01'',HieuLucDen=''2041-06-01'' WHERE MaLoaiGhe=@cgv_test_seat AND MaLoaiVe=@cgv_test_ticket AND HieuLucTu >= ''2041-01-01'' ORDER BY MaQuyTac',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T44 UPDATE loi rollback ca dong da sua truoc',
        'SET @cgv_test_actual=(SELECT COUNT(*) FROM PRICE_RULE WHERE MaLoaiGhe=@cgv_test_seat AND MaLoaiVe=@cgv_test_ticket AND ((HieuLucTu=''2041-01-01'' AND HieuLucDen=''2041-02-01'') OR (HieuLucTu=''2041-03-01'' AND HieuLucDen=''2041-04-01'')))',
        2, 0, NULL);
    CALL sp_TestPriceRule_Case('T45 UPDATE nhieu dong hop le',
        'UPDATE PRICE_RULE SET HieuLucTu=DATE_ADD(HieuLucTu,INTERVAL 6 MONTH),HieuLucDen=DATE_ADD(HieuLucDen,INTERVAL 6 MONTH) WHERE MaLoaiGhe=@cgv_test_seat AND MaLoaiVe=@cgv_test_ticket AND HieuLucTu >= ''2041-01-01'' ORDER BY MaQuyTac',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T46 UPDATE hop le da sua ca hai dong',
        'SET @cgv_test_actual=(SELECT COUNT(*) FROM PRICE_RULE WHERE MaLoaiGhe=@cgv_test_seat AND MaLoaiVe=@cgv_test_ticket AND ((HieuLucTu=''2041-07-01'' AND HieuLucDen=''2041-08-01'') OR (HieuLucTu=''2041-09-01'' AND HieuLucDen=''2041-10-01'')))',
        2, 0, NULL);
    CALL sp_TestPriceRule_Case('T47 Trung hoan toan khac gia',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-01'',''2030-01-31'',99999,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T48 Cung dau hieu luc, khac cuoi',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-01'',''2030-01-02'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T49 Cung cuoi hieu luc, khac dau',
        'INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES (''2D'',''TOI'',''2030-01-30'',''2030-01-31'',100000,@cgv_test_seat,@cgv_test_ticket)',
        NULL, 1644, 'RB15:');
    CALL sp_TestPriceRule_Case('T30 DELETE duoc phep',
        'DELETE FROM PRICE_RULE WHERE MaQuyTac = @cgv_rule_main',
        NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('T31 DELETE da bo quy tac',
        'SET @cgv_test_actual = (SELECT COUNT(*) FROM PRICE_RULE WHERE MaQuyTac = @cgv_rule_main)',
        0, 0, NULL);

    -- Giá thực lấy từ seed, không hardcode giá trong function.
    CALL sp_TestPriceRule_Case('F01 Nguoi lon 2D toi ghe thuong',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,1)', 95000, 0, NULL);
    CALL sp_TestPriceRule_Case('F02 HSSV 2D toi ghe thuong',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,2)', 75000, 0, NULL);
    CALL sp_TestPriceRule_Case('F03 Nguoi lon 2D toi ghe VIP',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,2,1)', 110000, 0, NULL);
    CALL sp_TestPriceRule_Case('F04 Nguoi lon 2D sang',
        'SET @cgv_test_actual = fn_GiaVeApDung(4,1,1)', 70000, 0, NULL);
    CALL sp_TestPriceRule_Case('F05 Tre em 2D sang',
        'SET @cgv_test_actual = fn_GiaVeApDung(4,1,3)', 55000, 0, NULL);
    CALL sp_TestPriceRule_Case('F06 Nguoi lon 2D chieu',
        'SET @cgv_test_actual = fn_GiaVeApDung(5,1,1)', 80000, 0, NULL);
    CALL sp_TestPriceRule_Case('F07 Dinh dang 3D',
        'SET @cgv_test_actual = fn_GiaVeApDung(7,1,1)', 120000, 0, NULL);
    CALL sp_TestPriceRule_Case('F08 Dinh dang IMAX',
        'SET @cgv_test_actual = fn_GiaVeApDung(6,1,1)', 180000, 0, NULL);
    CALL sp_TestPriceRule_Case('F09 IMAX ghe VIP',
        'SET @cgv_test_actual = fn_GiaVeApDung(6,2,1)', 200000, 0, NULL);
    CALL sp_TestPriceRule_Case('F10 Dinh dang 4DX, suat lich su',
        'SET @cgv_test_actual = fn_GiaVeApDung(3,1,1)', 190000, 0, NULL);
    CALL sp_TestPriceRule_Case('F11 Khong co gia cho to hop hop le',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,2,2)', NULL, 1644, 'Khong co quy tac');

    CALL sp_TestPriceRule_Case('F12 MaSuatChieu NULL',
        'SET @cgv_test_actual = fn_GiaVeApDung(NULL,1,1)', NULL, 1644, 'so nguyen duong');
    CALL sp_TestPriceRule_Case('F13 MaLoaiGhe NULL',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,NULL,1)', NULL, 1644, 'so nguyen duong');
    CALL sp_TestPriceRule_Case('F14 MaLoaiVe NULL',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,NULL)', NULL, 1644, 'so nguyen duong');
    CALL sp_TestPriceRule_Case('F15 MaSuatChieu bang 0',
        'SET @cgv_test_actual = fn_GiaVeApDung(0,1,1)', NULL, 1644, 'so nguyen duong');
    CALL sp_TestPriceRule_Case('F16 MaLoaiGhe bang 0',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,0,1)', NULL, 1644, 'so nguyen duong');
    CALL sp_TestPriceRule_Case('F17 MaLoaiVe bang 0',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,0)', NULL, 1644, 'so nguyen duong');
    CALL sp_TestPriceRule_Case('F18 MaSuatChieu am',
        'SET @cgv_test_actual = fn_GiaVeApDung(-1,1,1)', NULL, 1644, 'so nguyen duong');
    CALL sp_TestPriceRule_Case('F19 MaLoaiGhe am',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,-1,1)', NULL, 1644, 'so nguyen duong');
    CALL sp_TestPriceRule_Case('F20 MaLoaiVe am',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,-1)', NULL, 1644, 'so nguyen duong');
    CALL sp_TestPriceRule_Case('F21 Suat chieu khong ton tai',
        'SET @cgv_test_actual = fn_GiaVeApDung(@cgv_missing_showtime,1,1)', NULL, 1644, 'Suat chieu khong ton tai');
    CALL sp_TestPriceRule_Case('F22 Loai ghe khong ton tai',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,@cgv_missing_seat,1)', NULL, 1644, 'Loai ghe khong ton tai');
    CALL sp_TestPriceRule_Case('F23 Loai ve khong ton tai',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,@cgv_missing_ticket)', NULL, 1644, 'Loai ve khong ton tai');

    -- Các mốc đều ở 20h để kiểm tra hiệu lực riêng, không đổi khung giờ.
    INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES
    ('2D', 'TOI', '2031-01-01 20:00:00', '2031-02-01 20:00:00', 123000, @cgv_test_seat, @cgv_test_ticket),
    ('2D', 'TOI', '2031-02-01 20:00:00', '2031-03-01 20:00:00', 124000, @cgv_test_seat, @cgv_test_ticket);

    UPDATE SHOWTIME SET GioBatDau = '2031-01-01 19:59:59' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F24 Truoc dau hieu luc mot giay',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,@cgv_test_seat,@cgv_test_ticket)', NULL, 1644, 'Khong co quy tac');
    UPDATE SHOWTIME SET GioBatDau = '2031-01-01 20:00:00' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F25 Dung dau hieu luc',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,@cgv_test_seat,@cgv_test_ticket)', 123000, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau = '2031-02-01 19:59:59' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F26 Truoc bien chuyen gia mot giay',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,@cgv_test_seat,@cgv_test_ticket)', 123000, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau = '2031-02-01 20:00:00' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F27 Dung bien: lay gia moi',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,@cgv_test_seat,@cgv_test_ticket)', 124000, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau = '2031-03-01 19:59:59' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F28 Truoc cuoi hieu luc mot giay',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,@cgv_test_seat,@cgv_test_ticket)', 124000, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau = '2031-03-01 20:00:00' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F29 Dung cuoi hieu luc: het gia',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,@cgv_test_seat,@cgv_test_ticket)', NULL, 1644, 'Khong co quy tac');

    UPDATE SHOWTIME SET GioBatDau = '2026-11-08 00:00:00' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F30 Khung gio 00:00',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,1)', 70000, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau = '2026-11-08 11:59:59' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F31 Khung gio 11:59:59',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,1)', 70000, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau = '2026-11-08 12:00:00' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F32 Khung gio 12:00',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,1)', 80000, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau = '2026-11-08 17:59:59' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F33 Khung gio 17:59:59',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,1)', 80000, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau = '2026-11-08 18:00:00' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F34 Khung gio 18:00',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,1)', 95000, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau = '2026-11-08 23:59:59' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F35 Khung gio 23:59:59',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,1)', 95000, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau = '2025-06-01 20:00:00' WHERE MaSuatChieu = 8;
    CALL sp_TestPriceRule_Case('F36 Lay gia lich su, khong dung NOW',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,1)', 90000, 0, NULL);

    -- Mức giá biên và khoảng trống dùng dữ liệu riêng, không phụ thuộc seed.
    INSERT INTO PRICE_RULE (DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES
    ('2D','TOI','2032-01-01','2032-02-01',1,@cgv_test_seat,@cgv_test_ticket),
    ('2D','TOI','2032-03-01','2032-04-01',999999999999,@cgv_test_seat,@cgv_test_ticket);
    UPDATE SHOWTIME SET GioBatDau='2032-01-15 20:00:00' WHERE MaSuatChieu=8;
    CALL sp_TestPriceRule_Case('F38 Gia nho nhat hop le',
        'SET @cgv_test_actual=fn_GiaVeApDung(8,@cgv_test_seat,@cgv_test_ticket)', 1, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau='2032-03-15 20:00:00' WHERE MaSuatChieu=8;
    CALL sp_TestPriceRule_Case('F39 Gia toi da DECIMAL 12 chu so',
        'SET @cgv_test_actual=fn_GiaVeApDung(8,@cgv_test_seat,@cgv_test_ticket)', 999999999999, 0, NULL);
    UPDATE SHOWTIME SET GioBatDau='2032-02-15 20:00:00' WHERE MaSuatChieu=8;
    CALL sp_TestPriceRule_Case('F40 Khoang trong khong lay gia cu hoac gia gan nhat',
        'SET @cgv_test_actual=fn_GiaVeApDung(8,@cgv_test_seat,@cgv_test_ticket)', NULL, 1644, 'Khong co quy tac');
    UPDATE SHOWTIME SET GioBatDau='2026-11-08 20:00:00' WHERE MaSuatChieu=8;
    CALL sp_TestPriceRule_Case('F41 Ghe doi khong nhan gia ghe thuong',
        'SET @cgv_test_actual=fn_GiaVeApDung(8,3,1)', 220000, 0, NULL);
    CALL sp_TestPriceRule_Case('F42 Suat huy theo quy uoc tra gia hien tai',
        'SET @cgv_test_actual=fn_GiaVeApDung(9,1,1)', 95000, 0, NULL);
    CALL sp_TestPriceRule_Case('F43 Goi lap lai function trong mot SELECT',
        'SET @cgv_test_actual=(SELECT SUM(fn_GiaVeApDung(MaSuatChieu,1,1)) FROM SHOWTIME WHERE MaSuatChieu IN (4,5,8))',
        245000, 0, NULL);
    CALL sp_TestPriceRule_Case('F44 Doi gia bang quy tac',
        'UPDATE PRICE_RULE SET MucGia=96000 WHERE MaQuyTac=2', NULL, 0, NULL);
    CALL sp_TestPriceRule_Case('F45 Tra gia phan anh thay doi du lieu',
        'SET @cgv_test_actual=fn_GiaVeApDung(8,1,1)', 96000, 0, NULL);
    CALL sp_TestPriceRule_Case('F46 Gia ve da ban khong bi sua theo bang gia',
        'SET @cgv_test_actual=(SELECT COUNT(*) FROM TICKET WHERE MaVe IN (4,9,10) AND DonGia=95000)',
        3, 0, NULL);

    ROLLBACK;

    -- Tạo dữ liệu lỗi trong bảng TẠM cùng tên; chỉ che bảng thật ở phiên này.
    -- AS SELECT không sao chép trigger/FK/CHECK. Không DROP trigger đang dùng.
    -- Tạo trước khi gọi lại function để nó đọc bảng tạm có hai giá phù hợp.
    CREATE TEMPORARY TABLE PRICE_RULE AS SELECT * FROM PRICE_RULE;
    INSERT INTO PRICE_RULE (MaQuyTac, DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe)
    VALUES (-1, '2D', 'TOI', '2026-01-01', '2027-01-01', 99000, 1, 1);
    CALL sp_TestPriceRule_Case('F37 Nhieu quy tac: bao loi mo ho',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,1)', NULL, 1644, 'Co nhieu quy tac');
    UPDATE PRICE_RULE SET MucGia=95000 WHERE MaQuyTac=-1;
    CALL sp_TestPriceRule_Case('F47 Hai quy tac cung gia van la mo ho',
        'SET @cgv_test_actual=fn_GiaVeApDung(8,1,1)', NULL, 1644, 'Co nhieu quy tac');
    DELETE FROM PRICE_RULE WHERE MaQuyTac=-1;
    CALL sp_TestPriceRule_Case('F48 Goi lai sau loi va chi con mot quy tac',
        'SET @cgv_test_actual=fn_GiaVeApDung(8,1,1)', 95000, 0, NULL);
    INSERT INTO PRICE_RULE (MaQuyTac,DinhDangChieu,KhungGio,HieuLucTu,HieuLucDen,MucGia,MaLoaiGhe,MaLoaiVe) VALUES
    (-2,'2D','TOI','2026-01-01','2027-01-01',96000,1,1),
    (-3,'2D','TOI','2026-01-01','2027-01-01',97000,1,1);
    CALL sp_TestPriceRule_Case('F49 Ba quy tac phu hop',
        'SET @cgv_test_actual=fn_GiaVeApDung(8,1,1)', NULL, 1644, 'Co nhieu quy tac');
    DROP TEMPORARY TABLE PRICE_RULE;

    -- Đối chiếu dữ liệu thật sau rollback và sau khi bỏ bảng tạm.
    SET @cgv_test_actual = NULL;
    SET @cgv_price_data_preserved =
        (SELECT COUNT(*) FROM PRICE_RULE) = v_PriceCount
        AND (SELECT COALESCE(SUM(MucGia), 0) FROM PRICE_RULE) = v_PriceSum
        AND (SELECT COUNT(*) FROM SEAT_TYPE) = v_SeatTypeCount
        AND (SELECT COUNT(*) FROM TICKET_TYPE) = v_TicketTypeCount
        AND ((SELECT GioBatDau FROM SHOWTIME WHERE MaSuatChieu = 8) <=> v_ShowtimeTime);
    CALL sp_TestPriceRule_Case('C01 Du lieu mau duoc khoi phuc',
        'SET @cgv_test_actual = @cgv_price_data_preserved', 1, 0, NULL);
    CALL sp_TestPriceRule_Case('C02 Function van doc gia that',
        'SET @cgv_test_actual = fn_GiaVeApDung(8,1,1)', 95000, 0, NULL);

    SELECT ID, TestCase, Expected, Actual, Result FROM PriceRule_TestResults ORDER BY ID;
    SELECT COUNT(*) AS Total,
           SUM(Result = 'PASS') AS Passed,
           SUM(Result = 'FAIL') AS Failed
      FROM PriceRule_TestResults;
    SELECT COUNT(*) INTO v_Failures FROM PriceRule_TestResults WHERE Result = 'FAIL';
    IF v_Failures > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Kiem thu gia ve co FAIL; xem bang ket qua';
    END IF;
END$$

DELIMITER ;

CALL sp_TestPriceRule_Run();

DROP PROCEDURE sp_TestPriceRule_Run;
DROP PROCEDURE sp_TestPriceRule_Case;
DROP TEMPORARY TABLE PriceRule_TestResults;

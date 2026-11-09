-- =====================================================================
-- 2.2.2  TRIGGER TÍNH THUỘC TÍNH DẪN XUẤT: SỨC CHỨA PHÒNG CHIẾU (MySQL 8.0.16+)
--        trg_ScreeningRoom_BeforeInsert_SucChua
--        trg_Seat_AfterInsert_SucChua
--        trg_Seat_AfterDelete_SucChua
--        trg_Seat_AfterUpdate_SucChua
--
-- Bảng liên quan: SCREENING_ROOM, SEAT
--
-- ĐỐI CHIẾU EERD BTL1 & KIỂU DỮ LIỆU (sql/01_schema.sql):
--   SCREENING_ROOM.MaRap      INT NOT NULL (PK, FK -> CINEMA.MaRap)
--   SCREENING_ROOM.SoPhong    INT NOT NULL (PK - khóa bộ phận thực thể yếu)
--   SCREENING_ROOM.LoaiPhong  VARCHAR(10) NOT NULL ('THUONG', 'IMAX', '4DX')
--   SCREENING_ROOM.SucChua    INT NOT NULL DEFAULT 0 (thuộc tính dẫn xuất)
--   SEAT.MaRap                INT NOT NULL (PK, FK -> SCREENING_ROOM)
--   SEAT.SoPhong              INT NOT NULL (PK, FK -> SCREENING_ROOM)
--   SEAT.KyHieuHang           CHAR(2) NOT NULL (PK - thuộc tính đơn của Vị trí ghế)
--   SEAT.SoGhe                INT NOT NULL (PK - thuộc tính đơn của Vị trí ghế)
--   SEAT.MaLoaiGhe            INT NOT NULL (FK -> SEAT_TYPE.MaLoaiGhe)
--
-- CÁC THAO TÁC DML LÀM THAY ĐỔI THUỘC TÍNH DẪN XUẤT SucChua:
--   - SCREENING_ROOM: INSERT (khởi tạo sức chứa ban đầu của phòng chiếu)
--   - SEAT:           INSERT (thêm ghế mới vào phòng chiếu)
--   - SEAT:           DELETE (xóa ghế khỏi phòng chiếu)
--   - SEAT:           UPDATE (chuyển ghế từ phòng chiếu này sang phòng chiếu khác)
-- =====================================================================

USE cgv_db;
SET NAMES utf8mb4;

DROP TRIGGER IF EXISTS trg_ScreeningRoom_BeforeInsert_SucChua;
DROP TRIGGER IF EXISTS trg_Seat_AfterInsert_SucChua;
DROP TRIGGER IF EXISTS trg_Seat_AfterDelete_SucChua;
DROP TRIGGER IF EXISTS trg_Seat_AfterUpdate_SucChua;

DELIMITER $$

-- ---------------------------------------------------------------------
-- 1) KHỞI TẠO SỨC CHỨA KHI THÊM PHÒNG CHIẾU (BEFORE INSERT ON SCREENING_ROOM)
--    Dùng con trỏ duyệt các ghế thuộc phòng (NEW.MaRap, NEW.SoPhong)
--    trong bảng SEAT để gán giá trị ban đầu cho NEW.SucChua.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_ScreeningRoom_BeforeInsert_SucChua
BEFORE INSERT ON SCREENING_ROOM
FOR EACH ROW
BEGIN
    DECLARE v_Done       INT DEFAULT 0;
    DECLARE v_DemGhe     INT DEFAULT 0;
    DECLARE v_KyHieuHang CHAR(2);
    DECLARE v_SoGhe      INT;

    DECLARE cur_Ghe CURSOR FOR
        SELECT KyHieuHang, SoGhe
          FROM SEAT
         WHERE MaRap = NEW.MaRap
           AND SoPhong = NEW.SoPhong;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_Done = 1;

    OPEN cur_Ghe;
    FETCH cur_Ghe INTO v_KyHieuHang, v_SoGhe;

    WHILE v_Done = 0 DO
        SET v_DemGhe = v_DemGhe + 1;
        FETCH cur_Ghe INTO v_KyHieuHang, v_SoGhe;
    END WHILE;

    CLOSE cur_Ghe;

    SET NEW.SucChua = v_DemGhe;
END$$


-- ---------------------------------------------------------------------
-- 2) CẬP NHẬT SỨC CHỨA KHI THÊM GHẾ (AFTER INSERT ON SEAT)
--    Dùng con trỏ đếm lại tổng số ghế thực tế của phòng (NEW.MaRap, NEW.SoPhong)
--    và cập nhật vào SCREENING_ROOM.SucChua.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_Seat_AfterInsert_SucChua
AFTER INSERT ON SEAT
FOR EACH ROW
BEGIN
    DECLARE v_Done       INT DEFAULT 0;
    DECLARE v_DemGhe     INT DEFAULT 0;
    DECLARE v_KyHieuHang CHAR(2);
    DECLARE v_SoGhe      INT;

    DECLARE cur_Ghe CURSOR FOR
        SELECT KyHieuHang, SoGhe
          FROM SEAT
         WHERE MaRap = NEW.MaRap
           AND SoPhong = NEW.SoPhong;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_Done = 1;

    OPEN cur_Ghe;
    FETCH cur_Ghe INTO v_KyHieuHang, v_SoGhe;

    WHILE v_Done = 0 DO
        SET v_DemGhe = v_DemGhe + 1;
        FETCH cur_Ghe INTO v_KyHieuHang, v_SoGhe;
    END WHILE;

    CLOSE cur_Ghe;

    UPDATE SCREENING_ROOM
       SET SucChua = v_DemGhe
     WHERE MaRap = NEW.MaRap
       AND SoPhong = NEW.SoPhong;
END$$


-- ---------------------------------------------------------------------
-- 3) CẬP NHẬT SỨC CHỨA KHI XÓA GHẾ (AFTER DELETE ON SEAT)
--    Dùng con trỏ đếm lại tổng số ghế còn lại của phòng (OLD.MaRap, OLD.SoPhong)
--    và cập nhật vào SCREENING_ROOM.SucChua.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_Seat_AfterDelete_SucChua
AFTER DELETE ON SEAT
FOR EACH ROW
BEGIN
    DECLARE v_Done       INT DEFAULT 0;
    DECLARE v_DemGhe     INT DEFAULT 0;
    DECLARE v_KyHieuHang CHAR(2);
    DECLARE v_SoGhe      INT;

    DECLARE cur_Ghe CURSOR FOR
        SELECT KyHieuHang, SoGhe
          FROM SEAT
         WHERE MaRap = OLD.MaRap
           AND SoPhong = OLD.SoPhong;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_Done = 1;

    OPEN cur_Ghe;
    FETCH cur_Ghe INTO v_KyHieuHang, v_SoGhe;

    WHILE v_Done = 0 DO
        SET v_DemGhe = v_DemGhe + 1;
        FETCH cur_Ghe INTO v_KyHieuHang, v_SoGhe;
    END WHILE;

    CLOSE cur_Ghe;

    UPDATE SCREENING_ROOM
       SET SucChua = v_DemGhe
     WHERE MaRap = OLD.MaRap
       AND SoPhong = OLD.SoPhong;
END$$


-- ---------------------------------------------------------------------
-- 4) CẬP NHẬT SỨC CHỨA KHI SỬA GHẾ (AFTER UPDATE ON SEAT)
--    Nếu ghế được chuyển sang phòng chiếu khác (đổi MaRap hoặc SoPhong),
--    dùng con trỏ tính lại SucChua cho cả phòng cũ (OLD) và phòng mới (NEW).
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_Seat_AfterUpdate_SucChua
AFTER UPDATE ON SEAT
FOR EACH ROW
BEGIN
    DECLARE v_Done          INT DEFAULT 0;
    DECLARE v_DemGheCu      INT DEFAULT 0;
    DECLARE v_DemGheMoi     INT DEFAULT 0;
    DECLARE v_KyHieuHang    CHAR(2);
    DECLARE v_SoGhe         INT;

    DECLARE cur_GhePhongCu CURSOR FOR
        SELECT KyHieuHang, SoGhe
          FROM SEAT
         WHERE MaRap = OLD.MaRap
           AND SoPhong = OLD.SoPhong;

    DECLARE cur_GhePhongMoi CURSOR FOR
        SELECT KyHieuHang, SoGhe
          FROM SEAT
         WHERE MaRap = NEW.MaRap
           AND SoPhong = NEW.SoPhong;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_Done = 1;

    IF (OLD.MaRap <> NEW.MaRap) OR (OLD.SoPhong <> NEW.SoPhong) THEN
        -- Tính lại sức chứa phòng cũ
        SET v_Done = 0;
        OPEN cur_GhePhongCu;
        FETCH cur_GhePhongCu INTO v_KyHieuHang, v_SoGhe;

        WHILE v_Done = 0 DO
            SET v_DemGheCu = v_DemGheCu + 1;
            FETCH cur_GhePhongCu INTO v_KyHieuHang, v_SoGhe;
        END WHILE;

        CLOSE cur_GhePhongCu;

        UPDATE SCREENING_ROOM
           SET SucChua = v_DemGheCu
         WHERE MaRap = OLD.MaRap
           AND SoPhong = OLD.SoPhong;

        -- Tính lại sức chứa phòng mới
        SET v_Done = 0;
        OPEN cur_GhePhongMoi;
        FETCH cur_GhePhongMoi INTO v_KyHieuHang, v_SoGhe;

        WHILE v_Done = 0 DO
            SET v_DemGheMoi = v_DemGheMoi + 1;
            FETCH cur_GhePhongMoi INTO v_KyHieuHang, v_SoGhe;
        END WHILE;

        CLOSE cur_GhePhongMoi;

        UPDATE SCREENING_ROOM
           SET SucChua = v_DemGheMoi
         WHERE MaRap = NEW.MaRap
           AND SoPhong = NEW.SoPhong;
    END IF;
END$$

DELIMITER ;

-- Đồng bộ sức chứa cho dữ liệu mẫu có sẵn trong bảng SCREENING_ROOM
UPDATE SCREENING_ROOM sr
   SET sr.SucChua = (
       SELECT COUNT(*)
         FROM SEAT s
        WHERE s.MaRap = sr.MaRap
          AND s.SoPhong = sr.SoPhong
   );


-- =====================================================================
-- 10 TESTCASE (bôi đen khối bên dưới, nhấn Ctrl + / để bỏ comment và chạy)
-- =====================================================================
-- DROP TEMPORARY TABLE IF EXISTS AutoTest_Results;
-- CREATE TEMPORARY TABLE AutoTest_Results (
--     ID       INT AUTO_INCREMENT PRIMARY KEY,
--     TestCase VARCHAR(100),
--     Expected VARCHAR(50),
--     Actual   VARCHAR(50),
--     Result   VARCHAR(20)
-- );
--
-- DELETE FROM SEAT WHERE MaRap IN (998, 999);
-- DELETE FROM SCREENING_ROOM WHERE MaRap IN (998, 999);
-- DELETE FROM CINEMA WHERE MaRap IN (998, 999);
-- DELETE FROM SEAT_TYPE WHERE MaLoaiGhe = 999;
--
-- SET FOREIGN_KEY_CHECKS = 0;
-- INSERT INTO CINEMA (MaRap, Ten, SoDienThoai, SoNha, Duong, PhuongXa, QuanHuyen, TinhThanhPho, MaTKQuanLy, NgayBatDauQuanLy) VALUES
-- (998, 'CGV Auto Test 2', '0999888776', '1', 'A', 'B', 'C', 'D', 998, '2026-01-01'),
-- (999, 'CGV Auto Test 1', '0999888777', '1', 'A', 'B', 'C', 'D', 999, '2026-01-01');
-- SET FOREIGN_KEY_CHECKS = 1;
--
-- INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong, SucChua) VALUES
-- (998, 1, 'THUONG', 500),
-- (999, 1, 'THUONG', 500), (999, 2, 'IMAX', 500), (999, 3, '4DX', 500);
--
-- INSERT INTO SEAT_TYPE (MaLoaiGhe, TenLoaiGhe) VALUES (999, 'Ghế Auto Test');
--
-- -- TC1: Mass Insert (3 ghế P1, 2 ghế P2)
-- INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES
-- (999, 1, 'A', 1, 999), (999, 1, 'A', 2, 999), (999, 1, 'A', 3, 999),
-- (999, 2, 'B', 1, 999), (999, 2, 'B', 2, 999);
-- SET @P1 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 1);
-- SET @P2 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 2);
-- INSERT INTO AutoTest_Results (TestCase, Expected, Actual, Result) VALUES
-- ('TC1: Mass Insert (3 ghế P1, 2 ghế P2)', 'P1=3, P2=2', CONCAT('P1=', @P1, ', P2=', @P2), IF(@P1 = 3 AND @P2 = 2, 'PASS', 'FAIL'));
--
-- -- TC2: Update thông tin phụ (không đổi phòng)
-- UPDATE SEAT SET MaLoaiGhe = 1 WHERE MaRap = 999 AND SoPhong = 1;
-- SET @P1 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 1);
-- INSERT INTO AutoTest_Results (TestCase, Expected, Actual, Result) VALUES
-- ('TC2: Update thông tin phụ (Không đổi phòng)', 'P1=3', CONCAT('P1=', @P1), IF(@P1 = 3, 'PASS', 'FAIL'));
--
-- -- TC3: Mass Update (chuyển 2 ghế P1 -> P2)
-- UPDATE SEAT SET SoPhong = 2 WHERE MaRap = 999 AND SoPhong = 1 AND SoGhe IN (1, 2);
-- SET @P1 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 1);
-- SET @P2 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 2);
-- INSERT INTO AutoTest_Results (TestCase, Expected, Actual, Result) VALUES
-- ('TC3: Mass Update (Chuyển 2 ghế P1 -> P2)', 'P1=1, P2=4', CONCAT('P1=', @P1, ', P2=', @P2), IF(@P1 = 1 AND @P2 = 4, 'PASS', 'FAIL'));
--
-- -- TC4: Mass Delete (xóa sạch 4 ghế của P2)
-- DELETE FROM SEAT WHERE MaRap = 999 AND SoPhong = 2;
-- SET @P2 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 2);
-- INSERT INTO AutoTest_Results (TestCase, Expected, Actual, Result) VALUES
-- ('TC4: Mass Delete (Xóa sạch 4 ghế của P2)', 'P2=0', CONCAT('P2=', @P2), IF(@P2 = 0, 'PASS', 'FAIL'));
--
-- -- TC5: Multi-Room Insert (thêm vào 3 phòng cùng lúc)
-- INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES
-- (999, 1, 'C', 1, 999), (999, 1, 'C', 2, 999),
-- (999, 2, 'C', 1, 999), (999, 2, 'C', 2, 999), (999, 2, 'C', 3, 999),
-- (999, 3, 'C', 1, 999), (999, 3, 'C', 2, 999), (999, 3, 'C', 3, 999), (999, 3, 'C', 4, 999);
-- SET @P1 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 1);
-- SET @P2 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 2);
-- SET @P3 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 3);
-- INSERT INTO AutoTest_Results (TestCase, Expected, Actual, Result) VALUES
-- ('TC5: Multi-Room Insert (Thêm vào 3 phòng cùng lúc)', 'P1=3, P2=3, P3=4', CONCAT('P1=', @P1, ', P2=', @P2, ', P3=', @P3), IF(@P1 = 3 AND @P2 = 3 AND @P3 = 4, 'PASS', 'FAIL'));
--
-- -- TC6: PK Update (đổi hàng/số ghế, giữ nguyên phòng)
-- UPDATE SEAT SET KyHieuHang = 'Y', SoGhe = SoGhe + 10 WHERE MaRap = 999 AND SoPhong = 3;
-- SET @P3 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 3);
-- INSERT INTO AutoTest_Results (TestCase, Expected, Actual, Result) VALUES
-- ('TC6: PK Update (Đổi hàng/số ghế, giữ nguyên phòng)', 'P3=4', CONCAT('P3=', @P3), IF(@P3 = 4, 'PASS', 'FAIL'));
--
-- -- TC7: Partial Delete (xóa có điều kiện)
-- DELETE FROM SEAT WHERE MaRap = 999 AND SoPhong = 2 AND SoGhe <= 2;
-- SET @P2 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 2);
-- INSERT INTO AutoTest_Results (TestCase, Expected, Actual, Result) VALUES
-- ('TC7: Partial Delete (Chỉ xóa một nửa số ghế P2)', 'P2=1', CONCAT('P2=', @P2), IF(@P2 = 1, 'PASS', 'FAIL'));
--
-- -- TC8: Cross-Cinema Transfer (đổi ghế Rạp 999 -> Rạp 998)
-- UPDATE SEAT SET MaRap = 998 WHERE MaRap = 999 AND SoPhong = 1 AND KyHieuHang = 'C' AND SoGhe = 1;
-- SET @R999_P1 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 1);
-- SET @R998_P1 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 998 AND SoPhong = 1);
-- INSERT INTO AutoTest_Results (TestCase, Expected, Actual, Result) VALUES
-- ('TC8: Cross-Cinema (Đổi ghế Rạp 999 -> Rạp 998)', 'R999=2, R998=1', CONCAT('R999=', @R999_P1, ', R998=', @R998_P1), IF(@R999_P1 = 2 AND @R998_P1 = 1, 'PASS', 'FAIL'));
--
-- -- TC9: Swap Rooms (tráo đổi toàn bộ ghế P1 và P2)
-- UPDATE SEAT SET SoPhong = IF(SoPhong = 1, 2, 1) WHERE MaRap = 999 AND SoPhong IN (1, 2);
-- SET @P1 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 1);
-- SET @P2 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 2);
-- INSERT INTO AutoTest_Results (TestCase, Expected, Actual, Result) VALUES
-- ('TC9: Swap Rooms (Tráo đổi toàn bộ ghế P1 và P2)', 'P1=1, P2=2', CONCAT('P1=', @P1, ', P2=', @P2), IF(@P1 = 1 AND @P2 = 2, 'PASS', 'FAIL'));
--
-- -- TC10: Stress Test (Thêm -> Sửa -> Xóa 1 ghế liên tiếp)
-- INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe) VALUES (999, 3, 'Z', 99, 999);
-- UPDATE SEAT SET SoPhong = 1 WHERE MaRap = 999 AND SoPhong = 3 AND KyHieuHang = 'Z' AND SoGhe = 99;
-- DELETE FROM SEAT WHERE MaRap = 999 AND SoPhong = 1 AND KyHieuHang = 'Z' AND SoGhe = 99;
-- SET @P1 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 1);
-- SET @P3 = (SELECT SucChua FROM SCREENING_ROOM WHERE MaRap = 999 AND SoPhong = 3);
-- INSERT INTO AutoTest_Results (TestCase, Expected, Actual, Result) VALUES
-- ('TC10: Stress Test (Thêm -> Sửa -> Xóa 1 ghế nhanh)', 'P1=1, P3=4', CONCAT('P1=', @P1, ', P3=', @P3), IF(@P1 = 1 AND @P3 = 4, 'PASS', 'FAIL'));
--
-- SELECT ID, TestCase, Expected, Actual, Result FROM AutoTest_Results;
--
-- DELETE FROM SEAT WHERE MaRap IN (998, 999);
-- DELETE FROM SCREENING_ROOM WHERE MaRap IN (998, 999);
-- DELETE FROM CINEMA WHERE MaRap IN (998, 999);
-- DELETE FROM SEAT_TYPE WHERE MaLoaiGhe = 999;
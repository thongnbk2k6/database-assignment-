-- =====================================================================
-- 2.4 - Giá vé áp dụng: fn_GiaVeApDung(MaSuatChieu, MaLoaiGhe, MaLoaiVe)
-- Trả DECIMAL(12,0), cùng kiểu PRICE_RULE.MucGia; chưa trừ voucher/điểm.
--
-- QUY ƯỚC TRIỂN KHAI (report chưa xác định đầy đủ):
-- * Xét hiệu lực tại SHOWTIME.GioBatDau, không dùng NOW()/giờ đặt vé.
-- * Giờ địa phương trong DATETIME: SANG [00:00,12:00), CHIEU [12:00,18:00),
--   TOI [18:00,24:00). Phù hợp các suất mẫu 09:30, 12:30 và 18:00.
-- * Hiệu lực [HieuLucTu,HieuLucDen): gồm đầu, không gồm cuối.
-- * Có thể tra giá lịch sử/suất hủy; điều kiện mở đơn thuộc nghiệp vụ khác.
-- CURSOR + LOOP đáp ứng yêu cầu bài tập, duyệt các giá khớp trong một truy
-- vấn. Không lấy tùy ý LIMIT 1; phát hiện dòng thứ hai là báo dữ liệu lỗi.
-- NOT DETERMINISTIC vì kết quả phụ thuộc dữ liệu bảng có thể thay đổi.
-- Không sửa bảng hay cấu hình GLOBAL của server.
-- =====================================================================

USE cgv_db;
SET NAMES utf8mb4;

DROP FUNCTION IF EXISTS fn_GiaVeApDung;

DELIMITER $$

CREATE FUNCTION fn_GiaVeApDung (
    p_MaSuatChieu INT,
    p_MaLoaiGhe   INT,
    p_MaLoaiVe    INT
)
RETURNS DECIMAL(12,0)
NOT DETERMINISTIC
READS SQL DATA
SQL SECURITY INVOKER
BEGIN
    DECLARE v_GioBatDau     DATETIME DEFAULT NULL;
    DECLARE v_DinhDangChieu VARCHAR(5);
    DECLARE v_KhungGio      VARCHAR(5);
    DECLARE v_MucGia        DECIMAL(12,0);
    DECLARE v_GiaApDung     DECIMAL(12,0);
    DECLARE v_SoQuyTac      INT DEFAULT 0;
    DECLARE v_HetDuLieu     BOOLEAN DEFAULT FALSE;

    DECLARE cur_Gia CURSOR FOR
        SELECT pr.MucGia
          FROM PRICE_RULE pr
         WHERE pr.MaLoaiVe = p_MaLoaiVe
           AND pr.MaLoaiGhe = p_MaLoaiGhe
           AND pr.DinhDangChieu = v_DinhDangChieu
           AND pr.KhungGio = v_KhungGio
           AND pr.HieuLucTu <= v_GioBatDau
           AND v_GioBatDau < pr.HieuLucDen;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_HetDuLieu = TRUE;

    IF p_MaSuatChieu IS NULL OR p_MaSuatChieu <= 0
       OR p_MaLoaiGhe IS NULL OR p_MaLoaiGhe <= 0
       OR p_MaLoaiVe IS NULL OR p_MaLoaiVe <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'MaSuatChieu, MaLoaiGhe va MaLoaiVe phai la so nguyen duong';
    END IF;

    SELECT GioBatDau, DinhDangChieu
      INTO v_GioBatDau, v_DinhDangChieu
      FROM SHOWTIME
     WHERE MaSuatChieu = p_MaSuatChieu;

    -- SELECT không có dòng sẽ kích hoạt handler; biến giờ vẫn là NULL.
    IF v_GioBatDau IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Suat chieu khong ton tai';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM SEAT_TYPE WHERE MaLoaiGhe = p_MaLoaiGhe) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Loai ghe khong ton tai';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM TICKET_TYPE WHERE MaLoaiVe = p_MaLoaiVe) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Loai ve khong ton tai';
    END IF;

    IF TIME(v_GioBatDau) < '12:00:00' THEN
        SET v_KhungGio = 'SANG';
    ELSEIF TIME(v_GioBatDau) < '18:00:00' THEN
        SET v_KhungGio = 'CHIEU';
    ELSE
        SET v_KhungGio = 'TOI';
    END IF;

    SET v_HetDuLieu = FALSE;
    OPEN cur_Gia;
    doc_Gia: LOOP
        FETCH cur_Gia INTO v_MucGia;
        IF v_HetDuLieu THEN
            LEAVE doc_Gia;
        END IF;

        SET v_SoQuyTac = v_SoQuyTac + 1;
        IF v_SoQuyTac > 1 THEN
            CLOSE cur_Gia;
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Co nhieu quy tac gia phu hop; du lieu vi pham RB15';
        END IF;
        SET v_GiaApDung = v_MucGia;
    END LOOP doc_Gia;
    CLOSE cur_Gia;

    IF v_SoQuyTac = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Khong co quy tac gia phu hop';
    END IF;

    RETURN v_GiaApDung;
END$$

DELIMITER ;

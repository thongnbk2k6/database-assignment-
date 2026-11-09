-- =====================================================================
-- 2.2.1 - RB15: chống chồng lấn quy tắc giá (MySQL 8.0.16+)
-- INSERT có thể thêm khoảng trùng; UPDATE có thể đổi khoảng/điều kiện thành
-- trùng. DELETE chỉ bỏ một khoảng nên không thể tạo chồng lấn mới.
-- NOT NULL, CHECK chk_price_hieuluc, chk_price_gia và FK đã có trong schema.
-- Không tạo lại bảng và không sửa dữ liệu có sẵn.
--
-- Cùng (MaLoaiVe, MaLoaiGhe, DinhDangChieu, KhungGio), hai khoảng nửa mở
-- giao nhau khi A.HieuLucTu < B.HieuLucDen AND A.HieuLucDen > B.HieuLucTu.
-- MucGia không thuộc điều kiện: cùng giá vẫn không được chồng lấn.
--
-- GIỚI HẠN: phép đọc EXISTS không khóa/tuần tự hóa các giao dịch cùng ghi.
-- Trigger không bảo đảm chống race condition giữa các phiên đồng thời.
-- Xem docs/price_rule.md trước khi dùng trong luồng ghi giá đồng thời.
-- =====================================================================

USE cgv_db;
SET NAMES utf8mb4;

DROP TRIGGER IF EXISTS trg_PriceRule_BeforeInsert_Overlap;
DROP TRIGGER IF EXISTS trg_PriceRule_BeforeUpdate_Overlap;

DELIMITER $$

CREATE TRIGGER trg_PriceRule_BeforeInsert_Overlap
BEFORE INSERT ON PRICE_RULE
FOR EACH ROW
BEGIN
    -- Khoảng không hợp lệ để NOT NULL/CHECK xử lý, không báo nhầm lỗi overlap.
    IF NEW.HieuLucTu < NEW.HieuLucDen THEN
        IF EXISTS (
            SELECT 1
              FROM PRICE_RULE pr
             WHERE pr.MaLoaiVe = NEW.MaLoaiVe
               AND pr.MaLoaiGhe = NEW.MaLoaiGhe
               AND pr.DinhDangChieu = NEW.DinhDangChieu
               AND pr.KhungGio = NEW.KhungGio
               AND pr.HieuLucTu < NEW.HieuLucDen
               AND pr.HieuLucDen > NEW.HieuLucTu
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'RB15: Quy tac gia bi chong lan trong cung dieu kien ap dung';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_PriceRule_BeforeUpdate_Overlap
BEFORE UPDATE ON PRICE_RULE
FOR EACH ROW
BEGIN
    IF NEW.HieuLucTu < NEW.HieuLucDen THEN
        IF EXISTS (
            SELECT 1
              FROM PRICE_RULE pr
             -- OLD là dòng đang tồn tại, kể cả khi UPDATE sửa MaQuyTac.
             WHERE pr.MaQuyTac <> OLD.MaQuyTac
               AND pr.MaLoaiVe = NEW.MaLoaiVe
               AND pr.MaLoaiGhe = NEW.MaLoaiGhe
               AND pr.DinhDangChieu = NEW.DinhDangChieu
               AND pr.KhungGio = NEW.KhungGio
               AND pr.HieuLucTu < NEW.HieuLucDen
               AND pr.HieuLucDen > NEW.HieuLucTu
        ) THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'RB15: Quy tac gia bi chong lan trong cung dieu kien ap dung';
        END IF;
    END IF;
END$$

DELIMITER ;

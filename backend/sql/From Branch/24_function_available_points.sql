-- =====================================================================
-- 2.4  HÀM: TÍNH ĐIỂM KHẢ DỤNG CỦA KHÁCH HÀNG  (MySQL 8.0)
--      fn_AvailablePoints(p_MaTK) RETURNS INT
--
-- Bảng liên quan: USER_ACCOUNT, CUSTOMER, POINT_HISTORY, BOOKING
--
-- Điểm khả dụng = điểm tích lũy hợp lệ - điểm đang bị giữ
-- (RB11: số điểm dùng cho một đơn không được vượt số điểm khả dụng)
--
--   * Điểm tích lũy hợp lệ: duyệt POINT_HISTORY của khách bằng con trỏ.
--       - DIEU_CHINH (admin điều chỉnh): luôn tính.
--       - TICH/TIEU không gắn đơn: tính.
--       - TICH/TIEU gắn đơn: chỉ tính khi đơn DA_THANH_TOAN. Đơn bị hủy
--         hoặc hết hạn thì điểm tích không được nhận và điểm đã tiêu được
--         hoàn lại. Đơn đang chờ thanh toán được tính ở mục dưới.
--   * Điểm đang bị giữ: tổng SoDiemSuDung của các đơn CHO_THANH_TOAN còn
--     hạn giữ chỗ (HanGiuCho > NOW()). Hết hạn giữ thì điểm được nhả ra.
--   * Kết quả âm (dữ liệu vi phạm RB11) thì trả về 0.
--
-- Kiểm tra tham số: NULL, không tồn tại, không phải khách hàng -> báo lỗi.
-- Tài khoản bị khóa -> trả về 0 (không được dùng điểm).
--
-- Lưu ý MySQL: container bật binary log nên hàm phải khai báo
-- READS SQL DATA, nếu không sẽ gặp lỗi 1418 khi tạo hàm.
-- =====================================================================

USE cgv_db;
SET NAMES utf8mb4;

DROP FUNCTION IF EXISTS fn_AvailablePoints;

DELIMITER $$

CREATE FUNCTION fn_AvailablePoints (p_MaTK INT)
RETURNS INT
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_TrangThaiTK  VARCHAR(10);
    DECLARE v_Loai         VARCHAR(10);
    DECLARE v_SoDiem       INT;
    DECLARE v_TrangThaiDon VARCHAR(15);
    DECLARE v_TichLuy      INT DEFAULT 0;
    DECLARE v_DangGiu      INT DEFAULT 0;
    DECLARE v_KhaDung      INT DEFAULT 0;
    DECLARE v_ThongBao     VARCHAR(128);
    DECLARE v_Het          BOOLEAN DEFAULT FALSE;

    -- Lịch sử điểm của khách kèm trạng thái đơn (NULL nếu bản ghi không gắn
    -- đơn). Lấy trạng thái đơn ngay trong con trỏ để không phải SELECT ... INTO
    -- trong vòng lặp: câu đó không ra dòng sẽ kích hoạt handler NOT FOUND và
    -- làm vòng lặp dừng sớm.
    DECLARE cur_LichSu CURSOR FOR
        SELECT ph.LoaiBienDong, ph.SoDiemThayDoi, b.TrangThai
          FROM POINT_HISTORY ph
          LEFT JOIN BOOKING b ON b.MaDon = ph.MaDon
         WHERE ph.MaTKKhachHang = p_MaTK
         ORDER BY ph.SoThuTu;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_Het = TRUE;

    -- 1) Kiểm tra tham số đầu vào
    IF p_MaTK IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Mã tài khoản không được để trống';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM USER_ACCOUNT WHERE MaTaiKhoan = p_MaTK) THEN
        SET v_ThongBao = CONCAT('Tài khoản ', p_MaTK, ' không tồn tại');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_ThongBao;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM CUSTOMER WHERE MaTaiKhoan = p_MaTK) THEN
        SET v_ThongBao = CONCAT('Tài khoản ', p_MaTK,
                                ' không phải khách hàng, không có điểm thưởng');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_ThongBao;
    END IF;

    SELECT TrangThai INTO v_TrangThaiTK
      FROM USER_ACCOUNT
     WHERE MaTaiKhoan = p_MaTK;

    IF v_TrangThaiTK = 'KHOA' THEN
        RETURN 0;   -- tài khoản bị khóa không được dùng điểm
    END IF;

    -- 2) Cộng điểm tích lũy hợp lệ bằng con trỏ
    OPEN cur_LichSu;
    duyet_lich_su: LOOP
        FETCH cur_LichSu INTO v_Loai, v_SoDiem, v_TrangThaiDon;
        IF v_Het THEN
            LEAVE duyet_lich_su;
        END IF;

        -- DIEU_CHINH luôn tính; TICH (+) / TIEU (-) chỉ tính khi không gắn
        -- đơn hoặc đơn đã thanh toán. Đơn hủy/hết hạn/đang chờ thì bỏ qua.
        IF v_Loai = 'DIEU_CHINH'
           OR v_TrangThaiDon IS NULL
           OR v_TrangThaiDon = 'DA_THANH_TOAN' THEN
            SET v_TichLuy = v_TichLuy + v_SoDiem;
        END IF;
    END LOOP;
    CLOSE cur_LichSu;

    -- 3) Trừ điểm đang bị giữ bởi các đơn chờ thanh toán còn hạn giữ chỗ
    SELECT COALESCE(SUM(SoDiemSuDung), 0) INTO v_DangGiu
      FROM BOOKING
     WHERE MaTKKhachHang = p_MaTK
       AND TrangThai     = 'CHO_THANH_TOAN'
       AND HanGiuCho     > NOW();

    -- 4) Không trả về số âm
    SET v_KhaDung = v_TichLuy - v_DangGiu;
    IF v_KhaDung < 0 THEN
        SET v_KhaDung = 0;
    END IF;

    RETURN v_KhaDung;
END$$

DELIMITER ;

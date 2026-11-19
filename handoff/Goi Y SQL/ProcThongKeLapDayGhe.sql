-- =====================================================================
-- GỢI Ý THỦ TỤC THỐNG KÊ (Yêu cầu 2.3): THỐNG KÊ TỶ LỆ LẤP ĐẦY GHẾ
-- Phục vụ hiển thị dữ liệu thống kê cho Màn hình 3.3 (Cinema Admin)
-- Đã kiểm tra tương thích trên MySQL 8.0 với dữ liệu mẫu seed (02_seed.sql).
-- =====================================================================
--
-- Bảng liên quan: SHOWTIME, MOVIE, SCREENING_ROOM, CINEMA, SHOWTIME_SEAT
-- Đáp ứng yêu cầu 2.3: aggregate (COUNT/SUM), GROUP BY, HAVING, WHERE,
-- ORDER BY, liên kết 5 bảng. Màn hình 3.3 (Thống kê) gọi thủ tục này.
--
-- Cách tính (mỗi dòng = một suất chiếu không bị hủy):
--   SoGheDaBan   = số ghế TrangThaiGhe = 'DA_DAT'
--   SoGheDangGiu = số ghế 'DANG_GIU' còn hạn giữ (ThoiDiemHetHanGiu > p_ThoiDiemXet)
--                  -> ghế giữ đã quá hạn coi như đã nhả (RB7), không đếm.
--   TyLeLapDay   = (SoGheDaBan + SoGheDangGiu) / SucChua * 100
--                  SucChua do trigger 2.2.2 duy trì (04_triggers_room_capacity.sql).
--
-- Tham số (NULL = không lọc):
--   p_Thang, p_Nam     tháng/năm của giờ bắt đầu suất. Có tháng thì phải có năm.
--   p_MaPhim           chỉ thống kê một phim.
--   p_TyLeToiThieu     HAVING: chỉ lấy suất có tỷ lệ >= giá trị này (0..100).
--   p_ThoiDiemXet      mốc xét ghế đang giữ còn hạn; NULL -> NOW().
--                      Dữ liệu mẫu lấy "hiện tại" là 2026-11-06, có thể truyền
--                      '2026-11-06 10:25:00' để thấy ghế đang giữ của đơn 6.
-- =====================================================================

USE cgv_db;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_ThongKeLapDayGhe;

DELIMITER $$

CREATE PROCEDURE sp_ThongKeLapDayGhe (
    IN p_Thang          INT,
    IN p_Nam            INT,
    IN p_MaPhim         INT,
    IN p_TyLeToiThieu   DECIMAL(5,2),
    IN p_ThoiDiemXet    DATETIME
)
BEGIN
    DECLARE v_Moc DATETIME;

    -- Kiểm tra tham số đầu vào
    IF p_Thang IS NOT NULL AND (p_Thang < 1 OR p_Thang > 12) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tháng phải nằm trong khoảng 1 đến 12';
    END IF;

    IF p_Thang IS NOT NULL AND p_Nam IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Đã chọn tháng thì phải chọn năm';
    END IF;

    IF p_Nam IS NOT NULL AND (p_Nam < 2000 OR p_Nam > 2100) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Năm phải nằm trong khoảng 2000 đến 2100';
    END IF;

    IF p_TyLeToiThieu IS NOT NULL AND (p_TyLeToiThieu < 0 OR p_TyLeToiThieu > 100) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tỷ lệ lấp đầy tối thiểu phải từ 0 đến 100 (%)';
    END IF;

    IF p_MaPhim IS NOT NULL AND NOT EXISTS (SELECT 1 FROM MOVIE WHERE MaPhim = p_MaPhim) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Phim cần thống kê không tồn tại';
    END IF;

    SET v_Moc = COALESCE(p_ThoiDiemXet, NOW());

    SELECT st.MaSuatChieu,
           m.MaPhim,
           m.TenPhim,
           c.Ten                       AS TenRap,
           st.SoPhong,
           r.LoaiPhong,
           st.GioBatDau,
           st.DinhDangChieu,
           st.TrangThai,
           r.SucChua,
           SUM(ss.TrangThaiGhe = 'DA_DAT')                                    AS SoGheDaBan,
           SUM(ss.TrangThaiGhe = 'DANG_GIU' AND ss.ThoiDiemHetHanGiu > v_Moc) AS SoGheDangGiu,
           ROUND(100 * (SUM(ss.TrangThaiGhe = 'DA_DAT')
                      + SUM(ss.TrangThaiGhe = 'DANG_GIU' AND ss.ThoiDiemHetHanGiu > v_Moc))
                 / NULLIF(r.SucChua, 0), 2)                                   AS TyLeLapDay
      FROM SHOWTIME st
      JOIN MOVIE          m  ON m.MaPhim  = st.MaPhim
      JOIN SCREENING_ROOM r  ON r.MaRap   = st.MaRap AND r.SoPhong = st.SoPhong
      JOIN CINEMA         c  ON c.MaRap   = st.MaRap
      JOIN SHOWTIME_SEAT  ss ON ss.MaSuatChieu = st.MaSuatChieu
     WHERE st.TrangThai <> 'HUY'
       AND (p_Nam    IS NULL OR YEAR(st.GioBatDau)  = p_Nam)
       AND (p_Thang  IS NULL OR MONTH(st.GioBatDau) = p_Thang)
       AND (p_MaPhim IS NULL OR st.MaPhim = p_MaPhim)
     GROUP BY st.MaSuatChieu, m.MaPhim, m.TenPhim, c.Ten, st.SoPhong, r.LoaiPhong,
              st.GioBatDau, st.DinhDangChieu, st.TrangThai, r.SucChua
    HAVING TyLeLapDay >= COALESCE(p_TyLeToiThieu, 0)
     ORDER BY TyLeLapDay DESC, st.GioBatDau;
END$$

DELIMITER ;

-- =====================================================================
-- CHẠY THỬ
-- =====================================================================
-- CALL sp_ThongKeLapDayGhe(11, 2026, NULL, NULL, '2026-11-06 10:25:00'); -- mọi suất tháng 11/2026
-- CALL sp_ThongKeLapDayGhe(11, 2026, 6, NULL, '2026-11-06 10:25:00');    -- chỉ phim Dune: Part Two
-- CALL sp_ThongKeLapDayGhe(NULL, NULL, NULL, 5, NULL);                   -- HAVING: suất lấp đầy >= 5%
-- Ca lỗi:
-- CALL sp_ThongKeLapDayGhe(13, 2026, NULL, NULL, NULL);  -- tháng sai
-- CALL sp_ThongKeLapDayGhe(11, NULL, NULL, NULL, NULL);  -- thiếu năm
-- CALL sp_ThongKeLapDayGhe(NULL, NULL, 999, NULL, NULL); -- phim không tồn tại
-- CALL sp_ThongKeLapDayGhe(NULL, NULL, NULL, 150, NULL); -- tỷ lệ sai

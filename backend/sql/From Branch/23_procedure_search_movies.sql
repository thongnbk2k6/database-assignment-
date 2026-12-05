-- =====================================================================
-- 2.3  THỦ TỤC TRUY VẤN: TÌM KIẾM PHIM  (MySQL 8.0)
--      sp_SearchMovies
--
-- Bảng liên quan: MOVIE, MOVIE_GENRE, GENRE, SHOWTIME
--
-- Màn hình 3.2 gọi thủ tục này để hiển thị danh sách phim. Mỗi dòng là
-- một phim và có MaPhim, để nút Sửa/Xóa gọi sp_SuaPhim/sp_XoaPhim (2.1).
--
-- Tham số (NULL = không lọc theo tiêu chí đó):
--   p_TuKhoa     một phần tên phim (textbox); chuỗi rỗng cũng là không lọc.
--                Collation utf8mb4_unicode_ci bỏ qua hoa/thường và dấu,
--                nên 'mat biec' vẫn tìm ra 'Mắt Biếc'.
--   p_MaTheLoai  mã thể loại (combobox)
--   p_MaRap      chỉ lấy phim có suất MO_BAN tại rạp này (combobox)
--   p_Ngay       chỉ lấy phim có suất MO_BAN trong ngày này (date picker)
-- =====================================================================

USE cgv_db;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_SearchMovies;

DELIMITER $$

CREATE PROCEDURE sp_SearchMovies (
    IN p_TuKhoa     VARCHAR(200),
    IN p_MaTheLoai  INT,
    IN p_MaRap      INT,
    IN p_Ngay       DATE
)
BEGIN
    SELECT m.MaPhim,
           m.TenPhim,
           GROUP_CONCAT(g.TenTheLoai ORDER BY g.TenTheLoai SEPARATOR ', ') AS TheLoai,
           m.ThoiLuong,
           m.GioiHanDoTuoi,
           m.NgonNgu,
           m.NgayKhoiChieu,
           m.TrangThaiChieu,
           m.DaoDien
      FROM MOVIE m
      JOIN MOVIE_GENRE mg ON mg.MaPhim   = m.MaPhim
      JOIN GENRE g        ON g.MaTheLoai = mg.MaTheLoai
     WHERE (NULLIF(TRIM(p_TuKhoa), '') IS NULL
            OR m.TenPhim LIKE CONCAT('%', TRIM(p_TuKhoa), '%'))
       -- Lọc thể loại bằng EXISTS để cột TheLoai vẫn hiện đủ thể loại của phim
       AND (p_MaTheLoai IS NULL
            OR EXISTS (SELECT 1
                         FROM MOVIE_GENRE x
                        WHERE x.MaPhim    = m.MaPhim
                          AND x.MaTheLoai = p_MaTheLoai))
       -- Lọc theo suất chiếu bằng EXISTS: khi không chọn rạp/ngày thì
       -- phim chưa có suất chiếu vẫn hiện trong danh sách
       AND ((p_MaRap IS NULL AND p_Ngay IS NULL)
            OR EXISTS (SELECT 1
                         FROM SHOWTIME st
                        WHERE st.MaPhim    = m.MaPhim
                          AND st.TrangThai = 'MO_BAN'
                          AND (p_MaRap IS NULL OR st.MaRap = p_MaRap)
                          AND (p_Ngay  IS NULL OR DATE(st.GioBatDau) = p_Ngay)))
     GROUP BY m.MaPhim, m.TenPhim, m.ThoiLuong, m.GioiHanDoTuoi, m.NgonNgu,
              m.NgayKhoiChieu, m.TrangThaiChieu, m.DaoDien
     ORDER BY m.NgayKhoiChieu DESC, m.TenPhim;
END$$

DELIMITER ;

USE cgv_db;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_ThongKeSoGheDaBanTheoPhim;
DELIMITER $$

CREATE PROCEDURE sp_ThongKeSoGheDaBanTheoPhim(
    IN p_TuNgay        DATE,
    IN p_DenNgay       DATE,
    IN p_SoGheToiThieu INT
)
BEGIN
    SELECT m.MaPhim, m.TenPhim, COUNT(t.MaVe) AS SoGheDaBan
    FROM MOVIE AS m
    JOIN SHOWTIME AS s ON s.MaPhim = m.MaPhim
    JOIN BOOKING  AS b ON b.MaSuatChieu = s.MaSuatChieu
    JOIN TICKET   AS t ON t.MaDon = b.MaDon
    WHERE b.TrangThai = 'DA_THANH_TOAN'
      AND t.TrangThai <> 'DA_HUY'
      AND s.GioBatDau >= p_TuNgay
      AND s.GioBatDau <  p_DenNgay + INTERVAL 1 DAY
    GROUP BY m.MaPhim, m.TenPhim
    HAVING COUNT(t.MaVe) >= p_SoGheToiThieu
    ORDER BY SoGheDaBan DESC, m.MaPhim;
END$$

DELIMITER ;

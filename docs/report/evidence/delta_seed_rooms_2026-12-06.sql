-- Bổ sung phòng chiếu cho rạp 4, 5 (mỗi rạp 1 phòng thường, 24 ghế như các phòng mẫu khác).
-- Dành cho CSDL đã chạy delta_seed_2026-12-06.sql. Trigger SucChua tự cập nhật sức chứa.
SET NAMES utf8mb4;
USE cgv_db;
START TRANSACTION;

INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong) VALUES
(4, 1, 'THUONG'),
(5, 1, 'THUONG');

INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe)
-- Danh sách phòng lấy từ hằng, không đọc SCREENING_ROOM: trigger ghế cập nhật bảng này (tránh lỗi 1442)
SELECT r.MaRap, r.SoPhong, h.KyHieuHang, g.SoGhe, h.MaLoaiGhe
FROM (SELECT 4 AS MaRap, 1 AS SoPhong UNION ALL SELECT 5, 1) r
CROSS JOIN (SELECT 'A' AS KyHieuHang, 1 AS MaLoaiGhe UNION ALL
            SELECT 'B', 1 UNION ALL
            SELECT 'C', 2 UNION ALL
            SELECT 'D', 3) h
CROSS JOIN (SELECT 1 AS SoGhe UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL
            SELECT 4 UNION ALL SELECT 5 UNION ALL SELECT 6) g;

-- Đồng bộ SucChua phòng hợp trigger chưa được nạp (giống câu UPDATE cuối 04_triggers_room_capacity.sql)
UPDATE SCREENING_ROOM r
   SET r.SucChua = (SELECT COUNT(*) FROM SEAT s WHERE s.MaRap = r.MaRap AND s.SoPhong = r.SoPhong)
 WHERE r.MaRap IN (4, 5);

SELECT MaRap, SoPhong, SucChua FROM SCREENING_ROOM WHERE MaRap IN (4, 5);
COMMIT;

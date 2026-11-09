-- =====================================================================
-- 2.1  STORED PROCEDURE QUẢN LÝ PHIM  (MySQL 8.0.16+)
--      sp_ThemPhim / sp_SuaPhim / sp_XoaPhim
--
-- Bảng liên quan: MOVIE, MOVIE_GENRE, MOVIE_ACTOR, GENRE, SHOWTIME, REVIEW
--
-- GIẢ ĐỊNH VỀ KIỂU DỮ LIỆU (đối chiếu với sql/01_schema.sql, sửa nếu khác):
--   MOVIE.MaPhim         INT AUTO_INCREMENT
--   MOVIE.ThoiLuong      INT (phút)
--   MOVIE.NgayKhoiChieu  DATE
--   MOVIE.GioiHanDoTuoi  INT (0, 13, 16, 18)
--   MOVIE.TrangThaiChieu VARCHAR (giá trị hợp lệ do CHECK trong schema quyết định)
--   GENRE.MaTheLoai      INT
--   MOVIE_ACTOR.TenDienVien VARCHAR(<= 255)
--
-- Danh sách thể loại và diễn viên truyền vào dạng JSON array:
--   p_DsTheLoai  = '[1,3]'
--   p_DsDienVien = '["Steven Nguyễn","Quách Ngọc Ngoan"]'
-- =====================================================================

USE cgv_db;
SET NAMES utf8mb4;

DROP PROCEDURE IF EXISTS sp_ThemPhim;
DROP PROCEDURE IF EXISTS sp_SuaPhim;
DROP PROCEDURE IF EXISTS sp_XoaPhim;

DELIMITER $$

-- ---------------------------------------------------------------------
-- 1) THÊM PHIM
--    Quy tắc: tên không rỗng, thời lượng > 0, không trùng (tên + ngày
--    khởi chiếu), một phim thuộc ÍT NHẤT một thể loại và mọi thể loại
--    phải tồn tại. Toàn bộ thao tác nằm trong một transaction.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_ThemPhim (
    IN  p_TenPhim         VARCHAR(255),
    IN  p_ThoiLuong       INT,
    IN  p_NgayKhoiChieu   DATE,
    IN  p_NgonNgu         VARCHAR(100),
    IN  p_NoiDungTomTat   TEXT,
    IN  p_Trailer         VARCHAR(500),
    IN  p_Poster          VARCHAR(500),
    IN  p_GioiHanDoTuoi   INT,
    IN  p_TrangThaiChieu  VARCHAR(50),
    IN  p_DaoDien         VARCHAR(255),
    IN  p_DsTheLoai       JSON,
    IN  p_DsDienVien      JSON,
    OUT p_MaPhim          INT
)
BEGIN
    DECLARE v_SoTheLoai    INT DEFAULT 0;
    DECLARE v_SoTheLoaiHL  INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Kiểm tra dữ liệu đầu vào
    IF p_TenPhim IS NULL OR TRIM(p_TenPhim) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tên phim không được để trống';
    END IF;

    IF p_ThoiLuong IS NULL OR p_ThoiLuong <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Thời lượng phim phải lớn hơn 0';
    END IF;

    IF EXISTS (SELECT 1 FROM MOVIE
               WHERE TenPhim = TRIM(p_TenPhim)
                 AND NgayKhoiChieu <=> p_NgayKhoiChieu) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Phim đã tồn tại (trùng tên và ngày khởi chiếu)';
    END IF;

    IF p_DsTheLoai IS NULL OR JSON_TYPE(p_DsTheLoai) <> 'ARRAY'
       OR JSON_LENGTH(p_DsTheLoai) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Phim phải thuộc ít nhất một thể loại';
    END IF;

    SELECT COUNT(DISTINCT jt.id), COUNT(DISTINCT g.MaTheLoai)
      INTO v_SoTheLoai, v_SoTheLoaiHL
      FROM JSON_TABLE(p_DsTheLoai, '$[*]' COLUMNS (id INT PATH '$')) AS jt
      LEFT JOIN GENRE g ON g.MaTheLoai = jt.id;

    IF v_SoTheLoai <> v_SoTheLoaiHL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Có thể loại không tồn tại trong bảng GENRE';
    END IF;

    -- Ghi dữ liệu
    START TRANSACTION;

    INSERT INTO MOVIE (TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, NoiDungTomTat,
                       Trailer, Poster, GioiHanDoTuoi, TrangThaiChieu, DaoDien)
    VALUES (TRIM(p_TenPhim), p_ThoiLuong, p_NgayKhoiChieu, p_NgonNgu, p_NoiDungTomTat,
            p_Trailer, p_Poster, p_GioiHanDoTuoi, p_TrangThaiChieu, p_DaoDien);

    SET p_MaPhim = LAST_INSERT_ID();

    INSERT INTO MOVIE_GENRE (MaPhim, MaTheLoai)
    SELECT DISTINCT p_MaPhim, jt.id
      FROM JSON_TABLE(p_DsTheLoai, '$[*]' COLUMNS (id INT PATH '$')) AS jt;

    IF p_DsDienVien IS NOT NULL AND JSON_TYPE(p_DsDienVien) = 'ARRAY'
       AND JSON_LENGTH(p_DsDienVien) > 0 THEN
        INSERT INTO MOVIE_ACTOR (MaPhim, TenDienVien)
        SELECT DISTINCT p_MaPhim, TRIM(jt.ten)
          FROM JSON_TABLE(p_DsDienVien, '$[*]' COLUMNS (ten VARCHAR(255) PATH '$')) AS jt
         WHERE jt.ten IS NOT NULL AND TRIM(jt.ten) <> '';
    END IF;

    COMMIT;
END$$


-- ---------------------------------------------------------------------
-- 2) SỬA PHIM
--    - p_DsTheLoai / p_DsDienVien = NULL  -> giữ nguyên danh sách cũ.
--    - Nếu có giá trị -> thay thế toàn bộ danh sách cũ.
--    - Không cho đổi thời lượng khi phim còn suất chiếu chưa bắt đầu, vì
--      giờ kết thúc suất chiếu suy ra từ thời lượng và có thể làm vi phạm RB1
--      (chồng lấn lịch phòng).
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_SuaPhim (
    IN p_MaPhim          INT,
    IN p_TenPhim         VARCHAR(255),
    IN p_ThoiLuong       INT,
    IN p_NgayKhoiChieu   DATE,
    IN p_NgonNgu         VARCHAR(100),
    IN p_NoiDungTomTat   TEXT,
    IN p_Trailer         VARCHAR(500),
    IN p_Poster          VARCHAR(500),
    IN p_GioiHanDoTuoi   INT,
    IN p_TrangThaiChieu  VARCHAR(50),
    IN p_DaoDien         VARCHAR(255),
    IN p_DsTheLoai       JSON,
    IN p_DsDienVien      JSON
)
BEGIN
    DECLARE v_ThoiLuongCu  INT DEFAULT NULL;
    DECLARE v_SoTheLoai    INT DEFAULT 0;
    DECLARE v_SoTheLoaiHL  INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Kiểm tra dữ liệu đầu vào (không phụ thuộc trạng thái DB)
    IF p_TenPhim IS NULL OR TRIM(p_TenPhim) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tên phim không được để trống';
    END IF;

    IF p_ThoiLuong IS NULL OR p_ThoiLuong <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Thời lượng phim phải lớn hơn 0';
    END IF;

    IF p_DsTheLoai IS NOT NULL THEN
        IF JSON_TYPE(p_DsTheLoai) <> 'ARRAY' OR JSON_LENGTH(p_DsTheLoai) = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Phim phải thuộc ít nhất một thể loại';
        END IF;

        SELECT COUNT(DISTINCT jt.id), COUNT(DISTINCT g.MaTheLoai)
          INTO v_SoTheLoai, v_SoTheLoaiHL
          FROM JSON_TABLE(p_DsTheLoai, '$[*]' COLUMNS (id INT PATH '$')) AS jt
          LEFT JOIN GENRE g ON g.MaTheLoai = jt.id;

        IF v_SoTheLoai <> v_SoTheLoaiHL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Có thể loại không tồn tại trong bảng GENRE';
        END IF;
    END IF;

    START TRANSACTION;

    -- Khóa dòng phim để tránh sửa/xóa đồng thời
    SELECT ThoiLuong INTO v_ThoiLuongCu
      FROM MOVIE WHERE MaPhim = p_MaPhim FOR UPDATE;

    IF v_ThoiLuongCu IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Phim không tồn tại';
    END IF;

    IF EXISTS (SELECT 1 FROM MOVIE
               WHERE TenPhim = TRIM(p_TenPhim)
                 AND NgayKhoiChieu <=> p_NgayKhoiChieu
                 AND MaPhim <> p_MaPhim) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Đã có phim khác trùng tên và ngày khởi chiếu';
    END IF;

    IF p_ThoiLuong <> v_ThoiLuongCu
       AND EXISTS (SELECT 1 FROM SHOWTIME
                   WHERE MaPhim = p_MaPhim AND GioBatDau > NOW()) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Không đổi thời lượng khi phim còn suất chiếu chưa bắt đầu';
    END IF;

    UPDATE MOVIE
       SET TenPhim        = TRIM(p_TenPhim),
           ThoiLuong      = p_ThoiLuong,
           NgayKhoiChieu  = p_NgayKhoiChieu,
           NgonNgu        = p_NgonNgu,
           NoiDungTomTat  = p_NoiDungTomTat,
           Trailer        = p_Trailer,
           Poster         = p_Poster,
           GioiHanDoTuoi  = p_GioiHanDoTuoi,
           TrangThaiChieu = p_TrangThaiChieu,
           DaoDien        = p_DaoDien
     WHERE MaPhim = p_MaPhim;

    IF p_DsTheLoai IS NOT NULL THEN
        DELETE FROM MOVIE_GENRE WHERE MaPhim = p_MaPhim;
        INSERT INTO MOVIE_GENRE (MaPhim, MaTheLoai)
        SELECT DISTINCT p_MaPhim, jt.id
          FROM JSON_TABLE(p_DsTheLoai, '$[*]' COLUMNS (id INT PATH '$')) AS jt;
    END IF;

    IF p_DsDienVien IS NOT NULL THEN
        DELETE FROM MOVIE_ACTOR WHERE MaPhim = p_MaPhim;
        IF JSON_TYPE(p_DsDienVien) = 'ARRAY' AND JSON_LENGTH(p_DsDienVien) > 0 THEN
            INSERT INTO MOVIE_ACTOR (MaPhim, TenDienVien)
            SELECT DISTINCT p_MaPhim, TRIM(jt.ten)
              FROM JSON_TABLE(p_DsDienVien, '$[*]' COLUMNS (ten VARCHAR(255) PATH '$')) AS jt
             WHERE jt.ten IS NOT NULL AND TRIM(jt.ten) <> '';
        END IF;
    END IF;

    COMMIT;
END$$


-- ---------------------------------------------------------------------
-- 3) XÓA PHIM
--    Quy tắc (bổ sung chỗ report mục Q6 còn để ngỏ):
--    - Phim đã/đang có suất chiếu thì KHÔNG xóa, vì suất chiếu, đơn và vé
--      tham chiếu tới phim. Hãy đổi TrangThaiChieu bằng sp_SuaPhim.
--    - Phim đã có đánh giá thì KHÔNG xóa để giữ lịch sử đánh giá.
--    - Phim chưa có gì phát sinh thì xóa cùng MOVIE_GENRE, MOVIE_ACTOR.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_XoaPhim (
    IN p_MaPhim INT
)
BEGIN
    DECLARE v_TonTai INT DEFAULT NULL;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    -- Khóa dòng phim: chặn việc tạo suất chiếu mới cho phim này trong lúc xóa
    SELECT MaPhim INTO v_TonTai
      FROM MOVIE WHERE MaPhim = p_MaPhim FOR UPDATE;

    IF v_TonTai IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Phim không tồn tại';
    END IF;

    IF EXISTS (SELECT 1 FROM SHOWTIME WHERE MaPhim = p_MaPhim) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Phim đã có suất chiếu, không thể xóa. Hãy đổi trạng thái chiếu';
    END IF;

    IF EXISTS (SELECT 1 FROM REVIEW WHERE MaPhim = p_MaPhim) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Phim đã có đánh giá của khách hàng, không thể xóa';
    END IF;

    DELETE FROM MOVIE_GENRE WHERE MaPhim = p_MaPhim;
    DELETE FROM MOVIE_ACTOR WHERE MaPhim = p_MaPhim;
    DELETE FROM MOVIE       WHERE MaPhim = p_MaPhim;

    COMMIT;
END$$

DELIMITER ;


-- =====================================================================
-- CHẠY THỬ (bỏ comment từng khối để test; sửa TrangThaiChieu cho khớp CHECK)
-- =====================================================================
-- CALL sp_ThemPhim('Phim thử nghiệm', 120, '2026-12-01', 'Tiếng Việt',
--                  'Mô tả ngắn', NULL, NULL, 13, 'SAP_CHIEU', 'Đạo diễn A',
--                  '[1,2]', '["Diễn viên A","Diễn viên B"]', @ma);
-- SELECT @ma;
--
-- CALL sp_SuaPhim(@ma, 'Phim thử nghiệm (sửa)', 125, '2026-12-01', 'Tiếng Việt',
--                 'Mô tả mới', NULL, NULL, 16, 'SAP_CHIEU', 'Đạo diễn A',
--                 '[1]', NULL);
--
-- -- Các ca phải báo lỗi:
-- CALL sp_ThemPhim('', 120, '2026-12-01', NULL, NULL, NULL, NULL, 13, 'SAP_CHIEU', NULL, '[1]', NULL, @x);  -- tên rỗng
-- CALL sp_ThemPhim('X', 0,   '2026-12-01', NULL, NULL, NULL, NULL, 13, 'SAP_CHIEU', NULL, '[1]', NULL, @x);  -- thời lượng 0
-- CALL sp_ThemPhim('X', 90,  '2026-12-01', NULL, NULL, NULL, NULL, 13, 'SAP_CHIEU', NULL, '[]',  NULL, @x);  -- không có thể loại
-- CALL sp_ThemPhim('X', 90,  '2026-12-01', NULL, NULL, NULL, NULL, 13, 'SAP_CHIEU', NULL, '[999]', NULL, @x); -- thể loại không tồn tại
-- CALL sp_XoaPhim(1);       -- phim có suất chiếu trong seed -> bị từ chối
--
-- CALL sp_XoaPhim(@ma);     -- phim vừa thêm, chưa có suất chiếu -> xóa được

-- =====================================================================
-- 2.1  STORED PROCEDURE QUẢN LÝ PHIM  (MySQL 8.0.16+)
--      sp_ThemPhim / sp_SuaPhim / sp_XoaPhim
--
-- Đã đối chiếu với 01_schema.sql:
--   MOVIE: TenPhim(200), ThoiLuong(INT > 0), NgayKhoiChieu(DATE NOT NULL),
--          NgonNgu(50 NOT NULL), GioiHanDoTuoi VARCHAR(3) IN ('P','K','T13','T16','T18'),
--          TrangThaiChieu IN ('SAP_CHIEU','DANG_CHIEU','NGUNG_CHIEU')
--   MOVIE_GENRE, MOVIE_ACTOR (TenDienVien 100): ON DELETE CASCADE theo MOVIE
--   REVIEW: ON DELETE CASCADE theo MOVIE  -> sp_XoaPhim tự chặn trước để
--           không vô tình mất đánh giá
--   SHOWTIME.MaPhim: KHÔNG cascade; TrangThai IN ('MO_BAN','DA_CHIEU','HUY')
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
--    Quy tắc: tên, ngày khởi chiếu, ngôn ngữ không rỗng; thời lượng > 0;
--    không trùng (tên + ngày khởi chiếu); phim thuộc ÍT NHẤT một thể loại
--    và mọi thể loại phải tồn tại. Một transaction cho toàn bộ thao tác.
--    p_GioiHanDoTuoi = NULL -> 'P'; p_TrangThaiChieu = NULL -> 'SAP_CHIEU'.
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_ThemPhim (
    IN  p_TenPhim         VARCHAR(200),
    IN  p_ThoiLuong       INT,
    IN  p_NgayKhoiChieu   DATE,
    IN  p_NgonNgu         VARCHAR(50),
    IN  p_NoiDungTomTat   TEXT,
    IN  p_Trailer         VARCHAR(255),
    IN  p_Poster          VARCHAR(255),
    IN  p_GioiHanDoTuoi   VARCHAR(3),
    IN  p_TrangThaiChieu  VARCHAR(12),
    IN  p_DaoDien         VARCHAR(100),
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

    SET p_MaPhim = NULL;
    SET p_GioiHanDoTuoi  = COALESCE(p_GioiHanDoTuoi, 'P');
    SET p_TrangThaiChieu = COALESCE(p_TrangThaiChieu, 'SAP_CHIEU');

    -- Kiểm tra dữ liệu đầu vào
    IF p_TenPhim IS NULL OR TRIM(p_TenPhim) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tên phim không được để trống';
    END IF;

    IF p_ThoiLuong IS NULL OR p_ThoiLuong <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Thời lượng phim phải lớn hơn 0';
    END IF;

    IF p_NgayKhoiChieu IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ngày khởi chiếu không được để trống';
    END IF;

    IF p_NgonNgu IS NULL OR TRIM(p_NgonNgu) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ngôn ngữ không được để trống';
    END IF;

    IF p_GioiHanDoTuoi NOT IN ('P','K','T13','T16','T18') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Giới hạn độ tuổi phải là P, K, T13, T16 hoặc T18';
    END IF;

    IF p_TrangThaiChieu NOT IN ('SAP_CHIEU','DANG_CHIEU','NGUNG_CHIEU') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Trạng thái chiếu phải là SAP_CHIEU, DANG_CHIEU hoặc NGUNG_CHIEU';
    END IF;

    IF EXISTS (SELECT 1 FROM MOVIE
               WHERE TenPhim = TRIM(p_TenPhim)
                 AND NgayKhoiChieu = p_NgayKhoiChieu) THEN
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

    IF p_DsDienVien IS NOT NULL THEN
        IF JSON_TYPE(p_DsDienVien) <> 'ARRAY' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Danh sách diễn viên phải là mảng JSON';
        END IF;
        IF EXISTS (SELECT 1
                     FROM JSON_TABLE(p_DsDienVien, '$[*]' COLUMNS (ten VARCHAR(255) PATH '$')) AS jt
                    WHERE CHAR_LENGTH(TRIM(jt.ten)) > 100) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tên diễn viên dài quá 100 ký tự';
        END IF;
    END IF;

    -- Ghi dữ liệu
    START TRANSACTION;

    INSERT INTO MOVIE (TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, NoiDungTomTat,
                       Trailer, Poster, GioiHanDoTuoi, TrangThaiChieu, DaoDien)
    VALUES (TRIM(p_TenPhim), p_ThoiLuong, p_NgayKhoiChieu, TRIM(p_NgonNgu), p_NoiDungTomTat,
            p_Trailer, p_Poster, p_GioiHanDoTuoi, p_TrangThaiChieu, p_DaoDien);

    SET p_MaPhim = LAST_INSERT_ID();

    INSERT INTO MOVIE_GENRE (MaPhim, MaTheLoai)
    SELECT DISTINCT p_MaPhim, jt.id
      FROM JSON_TABLE(p_DsTheLoai, '$[*]' COLUMNS (id INT PATH '$')) AS jt;

    IF p_DsDienVien IS NOT NULL AND JSON_LENGTH(p_DsDienVien) > 0 THEN
        INSERT INTO MOVIE_ACTOR (MaPhim, TenDienVien)
        SELECT DISTINCT p_MaPhim, TRIM(jt.ten)
          FROM JSON_TABLE(p_DsDienVien, '$[*]' COLUMNS (ten VARCHAR(255) PATH '$')) AS jt
         WHERE jt.ten IS NOT NULL AND TRIM(jt.ten) <> '';
    END IF;

    COMMIT;
END$$


-- ---------------------------------------------------------------------
-- 2) SỬA PHIM
--    - p_DsTheLoai / p_DsDienVien = NULL -> giữ nguyên danh sách cũ;
--      có giá trị -> thay thế toàn bộ danh sách cũ.
--    - p_GioiHanDoTuoi / p_TrangThaiChieu = NULL -> giữ nguyên giá trị cũ.
--    - Không cho đổi thời lượng khi phim còn suất chiếu đang MO_BAN, vì giờ
--      kết thúc suất suy ra từ thời lượng và có thể làm vi phạm RB1
--      (chồng lấn lịch phòng).
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_SuaPhim (
    IN p_MaPhim          INT,
    IN p_TenPhim         VARCHAR(200),
    IN p_ThoiLuong       INT,
    IN p_NgayKhoiChieu   DATE,
    IN p_NgonNgu         VARCHAR(50),
    IN p_NoiDungTomTat   TEXT,
    IN p_Trailer         VARCHAR(255),
    IN p_Poster          VARCHAR(255),
    IN p_GioiHanDoTuoi   VARCHAR(3),
    IN p_TrangThaiChieu  VARCHAR(12),
    IN p_DaoDien         VARCHAR(100),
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

    IF p_NgayKhoiChieu IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ngày khởi chiếu không được để trống';
    END IF;

    IF p_NgonNgu IS NULL OR TRIM(p_NgonNgu) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ngôn ngữ không được để trống';
    END IF;

    IF p_GioiHanDoTuoi IS NOT NULL AND p_GioiHanDoTuoi NOT IN ('P','K','T13','T16','T18') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Giới hạn độ tuổi phải là P, K, T13, T16 hoặc T18';
    END IF;

    IF p_TrangThaiChieu IS NOT NULL
       AND p_TrangThaiChieu NOT IN ('SAP_CHIEU','DANG_CHIEU','NGUNG_CHIEU') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Trạng thái chiếu phải là SAP_CHIEU, DANG_CHIEU hoặc NGUNG_CHIEU';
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

    IF p_DsDienVien IS NOT NULL THEN
        IF JSON_TYPE(p_DsDienVien) <> 'ARRAY' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Danh sách diễn viên phải là mảng JSON';
        END IF;
        IF EXISTS (SELECT 1
                     FROM JSON_TABLE(p_DsDienVien, '$[*]' COLUMNS (ten VARCHAR(255) PATH '$')) AS jt
                    WHERE CHAR_LENGTH(TRIM(jt.ten)) > 100) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tên diễn viên dài quá 100 ký tự';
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
                 AND NgayKhoiChieu = p_NgayKhoiChieu
                 AND MaPhim <> p_MaPhim) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Đã có phim khác trùng tên và ngày khởi chiếu';
    END IF;

    IF p_ThoiLuong <> v_ThoiLuongCu
       AND EXISTS (SELECT 1 FROM SHOWTIME
                   WHERE MaPhim = p_MaPhim AND TrangThai = 'MO_BAN') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Không đổi thời lượng khi phim còn suất chiếu đang mở bán';
    END IF;

    UPDATE MOVIE
       SET TenPhim        = TRIM(p_TenPhim),
           ThoiLuong      = p_ThoiLuong,
           NgayKhoiChieu  = p_NgayKhoiChieu,
           NgonNgu        = TRIM(p_NgonNgu),
           NoiDungTomTat  = p_NoiDungTomTat,
           Trailer        = p_Trailer,
           Poster         = p_Poster,
           GioiHanDoTuoi  = COALESCE(p_GioiHanDoTuoi,  GioiHanDoTuoi),
           TrangThaiChieu = COALESCE(p_TrangThaiChieu, TrangThaiChieu),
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
        IF JSON_LENGTH(p_DsDienVien) > 0 THEN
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
--    - Phim đã/đang có suất chiếu (mọi trạng thái) thì KHÔNG xóa, vì
--      suất chiếu, đơn và vé tham chiếu tới phim. Hãy đổi TrangThaiChieu
--      thành NGUNG_CHIEU bằng sp_SuaPhim.
--    - Phim đã có đánh giá thì KHÔNG xóa (REVIEW có ON DELETE CASCADE nên
--      nếu không chặn thì đánh giá sẽ mất âm thầm).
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
            SET MESSAGE_TEXT = 'Phim đã có suất chiếu, không thể xóa. Hãy đổi trạng thái thành NGUNG_CHIEU';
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
-- CHẠY THỬ (bỏ comment từng khối để test)
-- Lưu ý: '[1,2]' giả định GENRE trong 02_seed.sql có mã 1 và 2;
--        kiểm tra bằng:  SELECT * FROM GENRE;
-- =====================================================================
-- CALL sp_ThemPhim('Phim thử nghiệm', 120, '2026-12-01', 'Tiếng Việt',
--                  'Mô tả ngắn', NULL, NULL, 'T13', 'SAP_CHIEU', 'Đạo diễn A',
--                  '[1,2]', '["Diễn viên A","Diễn viên B"]', @ma);
-- SELECT @ma;
-- SELECT * FROM MOVIE WHERE MaPhim = @ma;
-- SELECT * FROM MOVIE_GENRE WHERE MaPhim = @ma;
-- SELECT * FROM MOVIE_ACTOR WHERE MaPhim = @ma;
--
-- CALL sp_SuaPhim(@ma, 'Phim thử nghiệm (sửa)', 125, '2026-12-01', 'Tiếng Việt',
--                 'Mô tả mới', NULL, NULL, 'T16', NULL, 'Đạo diễn A',
--                 '[1]', NULL);
--
-- -- Các ca phải báo lỗi:
-- CALL sp_ThemPhim('', 120, '2026-12-01', 'Tiếng Việt', NULL, NULL, NULL, 'P', 'SAP_CHIEU', NULL, '[1]', NULL, @x);   -- tên rỗng
-- CALL sp_ThemPhim('X', 0,  '2026-12-01', 'Tiếng Việt', NULL, NULL, NULL, 'P', 'SAP_CHIEU', NULL, '[1]', NULL, @x);   -- thời lượng 0
-- CALL sp_ThemPhim('X', 90, '2026-12-01', 'Tiếng Việt', NULL, NULL, NULL, 'P', 'SAP_CHIEU', NULL, '[]',  NULL, @x);   -- không có thể loại
-- CALL sp_ThemPhim('X', 90, '2026-12-01', 'Tiếng Việt', NULL, NULL, NULL, 'P', 'SAP_CHIEU', NULL, '[999]', NULL, @x); -- thể loại không tồn tại
-- CALL sp_ThemPhim('X', 90, '2026-12-01', 'Tiếng Việt', NULL, NULL, NULL, 'T20', 'SAP_CHIEU', NULL, '[1]', NULL, @x); -- độ tuổi sai
--
-- -- Xóa:
-- SELECT DISTINCT MaPhim FROM SHOWTIME;   -- các phim đã có suất chiếu
-- CALL sp_XoaPhim(1);       -- nếu phim 1 có suất chiếu -> bị từ chối
-- CALL sp_XoaPhim(@ma);     -- phim vừa thêm, chưa có suất chiếu -> xóa được

-- =====================================================================
--  CGV Booking System - Mock data
--  Mốc "hiện tại" của dữ liệu: 2026-11-06
--  Suất 1-3 đã chiếu (có vé đã soát + review), suất 4-8 đang mở bán, suất 9 bị hủy.
-- =====================================================================
SET NAMES utf8mb4;
USE cgv_db;

-- ---------------------------------------------------------------------
-- MEMBERSHIP_TIER
-- ---------------------------------------------------------------------
INSERT INTO MEMBERSHIP_TIER (MaHang, TenHang, NguongChiTieu, TyLeTichDiem, QuyenLoi) VALUES
(1, 'MEMBER', 0,       5.00,  'Tích 5% giá trị đơn; quà sinh nhật 1 combo bắp nước'),
(2, 'VIP',    4000000, 7.00,  'Tích 7% giá trị đơn; 1 vé 2D miễn phí dịp sinh nhật; ưu tiên voucher VIP'),
(3, 'VVIP',   8000000, 10.00, 'Tích 10% giá trị đơn; 2 vé miễn phí dịp sinh nhật; quầy ưu tiên'),
(4, 'PLATINUM', 15000000, 12.00, 'Tích 12% giá trị đơn; 4 vé miễn phí mỗi năm; miễn phí đổi suất trước giờ chiếu'),
(5, 'DIAMOND',  25000000, 15.00, 'Tích 15% giá trị đơn; 6 vé miễn phí mỗi năm; phòng chờ riêng và quầy ưu tiên');

-- ---------------------------------------------------------------------
-- USER_ACCOUNT  (1-2, 21-23 admin; 3-10, 24-25 staff; 11-20 customer). Mật khẩu mẫu: 123456
-- ---------------------------------------------------------------------
INSERT INTO USER_ACCOUNT (MaTaiKhoan, Email, SoDienThoai, MatKhauBam, Ho, TenDem, Ten, LoaiTaiKhoan, TrangThai, ThoiDiemTao) VALUES
(1,  'admin.quang@cgvdemo.vn',   '0901000001', SHA2('123456',256), 'Trần',   'Minh',  'Quang', 'ADMIN',    'HOAT_DONG', '2026-01-02 08:00:00'),
(2,  'admin.lan@cgvdemo.vn',     '0901000002', SHA2('123456',256), 'Lê',     'Thị',   'Lan',   'ADMIN',    'HOAT_DONG', '2026-01-02 08:10:00'),
(3,  'nv.hung@cgvdemo.vn',       '0902000003', SHA2('123456',256), 'Phạm',   'Văn',   'Hùng',  'STAFF',    'HOAT_DONG', '2026-01-05 09:00:00'),
(4,  'nv.mai@cgvdemo.vn',        '0902000004', SHA2('123456',256), 'Ngô',    'Thị',   'Mai',   'STAFF',    'HOAT_DONG', '2026-02-10 09:00:00'),
(5,  'nv.tuan@cgvdemo.vn',       '0902000005', SHA2('123456',256), 'Đỗ',     'Anh',   'Tuấn',  'STAFF',    'HOAT_DONG', '2026-03-01 09:00:00'),
(6,  'nv.thao@cgvdemo.vn',       '0902000006', SHA2('123456',256), 'Vũ',     'Phương','Thảo',  'STAFF',    'HOAT_DONG', '2026-01-05 09:30:00'),
(7,  'nv.khoa@cgvdemo.vn',       '0902000007', SHA2('123456',256), 'Bùi',    'Đăng',  'Khoa',  'STAFF',    'HOAT_DONG', '2026-04-15 09:00:00'),
(8,  'nv.linh@cgvdemo.vn',       '0902000008', SHA2('123456',256), 'Hoàng',  'Mỹ',    'Linh',  'STAFF',    'HOAT_DONG', '2026-05-20 09:00:00'),
(9,  'nv.son@cgvdemo.vn',        '0902000009', SHA2('123456',256), 'Đinh',   'Công',  'Sơn',   'STAFF',    'HOAT_DONG', '2026-01-06 09:00:00'),
(10, 'nv.trang@cgvdemo.vn',      '0902000010', SHA2('123456',256), 'Lý',     'Thu',   'Trang', 'STAFF',    'HOAT_DONG', '2026-06-01 09:00:00'),
(11, 'an.nguyen@example.com',    '0903000011', SHA2('123456',256), 'Nguyễn', 'Văn',   'An',    'CUSTOMER', 'HOAT_DONG', '2026-02-14 20:15:00'),
(12, 'binh.tran@example.com',    '0903000012', SHA2('123456',256), 'Trần',   'Thanh', 'Bình',  'CUSTOMER', 'HOAT_DONG', '2026-03-03 19:00:00'),
(13, 'chi.le@example.com',       '0903000013', SHA2('123456',256), 'Lê',     'Bảo',   'Chi',   'CUSTOMER', 'HOAT_DONG', '2026-10-20 10:00:00'),
(14, 'dung.pham@example.com',    '0903000014', SHA2('123456',256), 'Phạm',   'Tiến',  'Dũng',  'CUSTOMER', 'HOAT_DONG', '2025-06-11 21:30:00'),
(15, 'giang.hoang@example.com',  '0903000015', SHA2('123456',256), 'Hoàng',  'Hà',    'Giang', 'CUSTOMER', 'HOAT_DONG', '2026-07-07 07:07:00'),
(16, 'hieu.vo@example.com',      '0903000016', SHA2('123456',256), 'Võ',     'Minh',  'Hiếu',  'CUSTOMER', 'HOAT_DONG', '2026-08-18 12:00:00'),
(17, 'khanh.dang@example.com',   '0903000017', SHA2('123456',256), 'Đặng',   'Ngọc',  'Khánh', 'CUSTOMER', 'HOAT_DONG', '2025-12-24 18:45:00'),
(18, 'long.bui@example.com',     '0903000018', SHA2('123456',256), 'Bùi',    'Hải',   'Long',  'CUSTOMER', 'HOAT_DONG', '2026-09-09 09:09:00'),
(19, 'my.do@example.com',        '0903000019', SHA2('123456',256), 'Đỗ',     'Trà',   'My',    'CUSTOMER', 'HOAT_DONG', '2026-04-30 16:20:00'),
(20, 'nam.ngo@example.com',      '0903000020', SHA2('123456',256), 'Ngô',    NULL,    'Nam',   'CUSTOMER', 'KHOA',      '2026-05-01 11:11:00'),
(21, 'admin.hoa@cgvdemo.vn',     '0901000021', SHA2('123456',256), 'Nguyễn', 'Thị',   'Hoa',   'ADMIN',    'HOAT_DONG', '2026-03-15 08:00:00'),
(22, 'admin.duc@cgvdemo.vn',     '0901000022', SHA2('123456',256), 'Phan',   'Minh',  'Đức',   'ADMIN',    'HOAT_DONG', '2026-06-01 08:00:00'),
(23, 'admin.vy@cgvdemo.vn',      '0901000023', SHA2('123456',256), 'Trương', 'Tường', 'Vy',    'ADMIN',    'KHOA',      '2026-02-01 08:00:00'),
(24, 'nv.phuc@cgvdemo.vn',       '0902000024', SHA2('123456',256), 'Lâm',    'Hoàng', 'Phúc',  'STAFF',    'HOAT_DONG', '2026-10-15 09:00:00'),
(25, 'nv.yen@cgvdemo.vn',        '0902000025', SHA2('123456',256), 'Mai',    'Hải',   'Yến',   'STAFF',    'HOAT_DONG', '2026-10-20 09:00:00');

-- CapQuyen: 3 toàn quyền, 2 quản lý vận hành (suất chiếu, giá, voucher), 1 biên tập nội dung phim
INSERT INTO ADMIN (MaTaiKhoan, CapQuyen) VALUES
(1, 3),
(2, 2),
(21, 2),
(22, 1),
(23, 1);   -- tài khoản 23 đã bị khóa, vẫn giữ bản ghi ADMIN để tra cứu lịch sử

INSERT INTO CUSTOMER (MaTaiKhoan, GioiTinh, NgaySinh, MaHang) VALUES
(11, 'NAM', '2000-05-12', 2),
(12, 'NAM', '2003-09-01', 1),
(13, 'NU',  '2005-11-20', 1),
(14, 'NAM', '1995-02-28', 3),
(15, 'NU',  '2001-07-15', 1),
(16, 'NAM', '2004-12-03', 1),
(17, 'NU',  '1998-03-08', 2),
(18, 'NAM', '2006-01-30', 1),
(19, 'NU',  '2002-10-10', 1),
(20, 'NAM', '1999-08-19', 1);

-- ---------------------------------------------------------------------
-- CINEMA + STAFF: tham chiếu vòng (rạp cần quản lý, nhân viên cần rạp)
-- -> tắt kiểm tra FK trong lúc chèn, dữ liệu đã được sắp đúng RB13.
-- ---------------------------------------------------------------------
SET FOREIGN_KEY_CHECKS = 0;

INSERT INTO CINEMA (MaRap, Ten, SoDienThoai, SoNha, Duong, PhuongXa, QuanHuyen, TinhThanhPho, MaTKQuanLy, NgayBatDauQuanLy) VALUES
(1, 'CGV Vincom Đồng Khởi', '02839360001', '72',  'Lê Thánh Tôn',       'Bến Nghé',     'Quận 1',       'TP. Hồ Chí Minh', 3, '2026-01-05'),
(2, 'CGV Aeon Tân Phú',     '02839360002', '30',  'Bờ Bao Tân Thắng',   'Sơn Kỳ',       'Quận Tân Phú', 'TP. Hồ Chí Minh', 6, '2026-01-05'),
(3, 'CGV Vincom Bà Triệu',  '02439360003', '191', 'Bà Triệu',           'Lê Đại Hành',  'Hai Bà Trưng', 'Hà Nội',          9, '2026-01-06'),
-- Rạp 4, 5 mới tiếp nhận tháng 11/2026, mỗi rạp một phòng thường, chưa xếp suất chiếu
(4, 'CGV Crescent Mall',    '02839360004', '101', 'Tôn Dật Tiên',       'Tân Phú',      'Quận 7',       'TP. Hồ Chí Minh', 24, '2026-11-01'),
(5, 'CGV Vincom Đà Nẵng',   '02363936005', '910A','Ngô Quyền',          'An Hải Bắc',   'Sơn Trà',      'Đà Nẵng',         25, '2026-11-01');

INSERT INTO STAFF (MaTaiKhoan, MaNhanVien, ChucVu, NgayVaoLam, MaRap, MaTKGiamSat) VALUES
(3,  'NV001', 'Quản lý rạp',   '2026-01-05', 1, NULL),
(4,  'NV002', 'Bán vé',        '2026-02-10', 1, 3),
(5,  'NV003', 'Soát vé',       '2026-03-01', 1, 3),
(6,  'NV004', 'Quản lý rạp',   '2026-01-05', 2, NULL),
(7,  'NV005', 'Bán vé',        '2026-04-15', 2, 6),
(8,  'NV006', 'Soát vé',       '2026-05-20', 2, 6),
(9,  'NV007', 'Quản lý rạp',   '2026-01-06', 3, NULL),
(10, 'NV008', 'Bán vé',        '2026-06-01', 3, 9),
(24, 'NV009', 'Quản lý rạp',   '2026-10-15', 4, NULL),
(25, 'NV010', 'Quản lý rạp',   '2026-10-20', 5, NULL);

SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- PHIM
-- ---------------------------------------------------------------------
INSERT INTO GENRE (MaTheLoai, TenTheLoai) VALUES
(1, 'Hành động'), (2, 'Khoa học viễn tưởng'), (3, 'Tâm lý'), (4, 'Hoạt hình'),
(5, 'Tình cảm'),  (6, 'Phiêu lưu'),           (7, 'Hồi hộp'), (8, 'Hài');

INSERT INTO MOVIE (MaPhim, TenPhim, ThoiLuong, NgayKhoiChieu, NgonNgu, NoiDungTomTat, Trailer, Poster, GioiHanDoTuoi, TrangThaiChieu, DaoDien) VALUES
(1, 'Inception',                148, '2026-10-24', 'Tiếng Anh',  'Một kẻ trộm chuyên xâm nhập giấc mơ nhận nhiệm vụ cấy một ý tưởng vào tiềm thức mục tiêu.',  'https://example.com/trailer/inception',    'https://example.com/poster/inception.jpg',    'T13', 'DANG_CHIEU',  'Christopher Nolan'),
(2, 'Interstellar',             169, '2026-10-17', 'Tiếng Anh',  'Một nhóm phi hành gia du hành qua hố đen để tìm hành tinh mới cho nhân loại.',               'https://example.com/trailer/interstellar', 'https://example.com/poster/interstellar.jpg', 'T13', 'DANG_CHIEU',  'Christopher Nolan'),
(3, 'Parasite',                 132, '2026-10-10', 'Tiếng Hàn',  'Một gia đình nghèo lần lượt len lỏi vào làm việc cho một gia đình giàu có.',                  'https://example.com/trailer/parasite',     'https://example.com/poster/parasite.jpg',     'T16', 'DANG_CHIEU',  'Bong Joon-ho'),
(4, 'Spirited Away',            125, '2026-10-31', 'Tiếng Nhật', 'Cô bé Chihiro lạc vào thế giới thần linh và phải tìm cách cứu cha mẹ.',                      'https://example.com/trailer/spirited',     'https://example.com/poster/spirited.jpg',     'P',   'DANG_CHIEU',  'Hayao Miyazaki'),
(5, 'Mắt Biếc',                 117, '2026-10-31', 'Tiếng Việt', 'Câu chuyện tình đơn phương của Ngạn dành cho Hà Lan từ làng Đo Đo đến thành phố.',           'https://example.com/trailer/matbiec',      'https://example.com/poster/matbiec.jpg',      'T13', 'DANG_CHIEU',  'Victor Vũ'),
(6, 'Dune: Part Two',           166, '2026-10-24', 'Tiếng Anh',  'Paul Atreides liên minh với người Fremen để trả thù những kẻ đã hủy diệt gia tộc mình.',      'https://example.com/trailer/dune2',        'https://example.com/poster/dune2.jpg',        'T13', 'DANG_CHIEU',  'Denis Villeneuve'),
(7, 'Avatar: The Way of Water', 192, '2026-11-01', 'Tiếng Anh',  'Gia đình Jake Sully rời rừng đến vùng biển của tộc Metkayina để lánh nạn.',                  'https://example.com/trailer/avatar2',      'https://example.com/poster/avatar2.jpg',      'T13', 'DANG_CHIEU',  'James Cameron'),
(8, 'Hành Tinh Cát Đỏ',         110, '2026-12-18', 'Tiếng Việt', 'Phim mẫu (sắp chiếu) dùng để demo chức năng thêm/sửa/xóa phim.',                              NULL,                                       NULL,                                          'K',   'SAP_CHIEU',   'Đạo diễn Demo');

INSERT INTO MOVIE_GENRE (MaPhim, MaTheLoai) VALUES
(1, 1), (1, 2), (1, 7),
(2, 2), (2, 6), (2, 3),
(3, 3), (3, 7), (3, 8),
(4, 4), (4, 6),
(5, 5), (5, 3),
(6, 2), (6, 1), (6, 6),
(7, 2), (7, 6), (7, 1),
(8, 2), (8, 8);

INSERT INTO MOVIE_ACTOR (MaPhim, TenDienVien) VALUES
(1, 'Leonardo DiCaprio'), (1, 'Joseph Gordon-Levitt'), (1, 'Elliot Page'),
(2, 'Matthew McConaughey'), (2, 'Anne Hathaway'), (2, 'Jessica Chastain'),
(3, 'Song Kang-ho'), (3, 'Choi Woo-shik'), (3, 'Park So-dam'),
(4, 'Rumi Hiiragi'), (4, 'Miyu Irino'),
(5, 'Trần Nghĩa'), (5, 'Trúc Anh'),
(6, 'Timothée Chalamet'), (6, 'Zendaya'), (6, 'Rebecca Ferguson'),
(7, 'Sam Worthington'), (7, 'Zoe Saldaña'), (7, 'Sigourney Weaver'),
(8, 'Diễn viên Demo A'), (8, 'Diễn viên Demo B');

-- ---------------------------------------------------------------------
-- PHÒNG & GHẾ
-- Mỗi phòng 4 hàng x 6 ghế = 24 ghế: A,B thường; C VIP; D ghế đôi
-- ---------------------------------------------------------------------
-- Loại 4, 5 chưa được gán cho ghế nào và chưa có quy tắc giá (dự phòng cho phòng nâng cấp)
INSERT INTO SEAT_TYPE (MaLoaiGhe, TenLoaiGhe) VALUES
(1, 'Thường'), (2, 'VIP'), (3, 'Đôi'), (4, 'Ghế nằm'), (5, 'Ghế cho người khuyết tật');

INSERT INTO SCREENING_ROOM (MaRap, SoPhong, LoaiPhong) VALUES
(1, 1, 'THUONG'),
(1, 2, 'IMAX'),
(2, 1, 'THUONG'),
(2, 2, '4DX'),
(3, 1, 'THUONG'),
(4, 1, 'THUONG'),
(5, 1, 'THUONG');

INSERT INTO SEAT (MaRap, SoPhong, KyHieuHang, SoGhe, MaLoaiGhe)
SELECT r.MaRap, r.SoPhong, h.KyHieuHang, g.SoGhe, h.MaLoaiGhe
FROM SCREENING_ROOM r
CROSS JOIN (SELECT 'A' AS KyHieuHang, 1 AS MaLoaiGhe UNION ALL
            SELECT 'B', 1 UNION ALL
            SELECT 'C', 2 UNION ALL
            SELECT 'D', 3) h
CROSS JOIN (SELECT 1 AS SoGhe UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL
            SELECT 4 UNION ALL SELECT 5 UNION ALL SELECT 6) g;

-- ---------------------------------------------------------------------
-- SHOWTIME  (đã kiểm tra RB1: cách nhau >= 15 phút; RB2: IMAX/4DX đúng phòng)
-- ---------------------------------------------------------------------
INSERT INTO SHOWTIME (MaSuatChieu, GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, MaTKAdminTao) VALUES
(1, '2026-11-01 19:00:00', 'IMAX', 'DA_CHIEU', 2, 1, 2, 1),
(2, '2026-11-02 18:00:00', '2D',   'DA_CHIEU', 3, 1, 1, 1),
(3, '2026-11-03 20:00:00', '4DX',  'DA_CHIEU', 6, 2, 2, 2),
(4, '2026-11-07 09:30:00', '2D',   'MO_BAN',   4, 1, 1, 1),
(5, '2026-11-07 12:30:00', '2D',   'MO_BAN',   5, 1, 1, 1),
(6, '2026-11-07 19:00:00', 'IMAX', 'MO_BAN',   6, 1, 2, 2),
(7, '2026-11-08 18:30:00', '3D',   'MO_BAN',   7, 2, 1, 2),
(8, '2026-11-08 20:00:00', '2D',   'MO_BAN',   1, 3, 1, 1),
(9, '2026-11-09 19:00:00', '2D',   'HUY',      3, 2, 1, 2);

-- Sinh SHOWTIME_SEAT cho mọi ghế của phòng chiếu mỗi suất (mặc định TRONG)
INSERT INTO SHOWTIME_SEAT (MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe)
SELECT st.MaSuatChieu, s.MaRap, s.SoPhong, s.KyHieuHang, s.SoGhe
FROM SHOWTIME st
JOIN SEAT s ON s.MaRap = st.MaRap AND s.SoPhong = st.SoPhong;

-- ---------------------------------------------------------------------
-- GIÁ VÉ
-- ---------------------------------------------------------------------
INSERT INTO TICKET_TYPE (MaLoaiVe, TenLoaiVe) VALUES
(1, 'Người lớn'), (2, 'Học sinh - Sinh viên'), (3, 'Trẻ em'),
(4, 'Người cao tuổi'), (5, 'Thành viên U22');

INSERT INTO PRICE_RULE (MaQuyTac, DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES
-- quy tắc cũ, tiếp giáp (không chồng lấn) với quy tắc 2 -> minh họa RB15
(1,  '2D',   'TOI',   '2025-01-01 00:00:00', '2026-01-01 00:00:00',  90000, 1, 1),
(2,  '2D',   'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00',  95000, 1, 1),
(3,  '2D',   'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00', 110000, 2, 1),
(4,  '2D',   'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00', 220000, 3, 1),
(5,  '2D',   'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00',  75000, 1, 2),
(6,  '2D',   'SANG',  '2026-01-01 00:00:00', '2027-01-01 00:00:00',  70000, 1, 1),
(7,  '2D',   'SANG',  '2026-01-01 00:00:00', '2027-01-01 00:00:00',  55000, 1, 3),
(8,  '2D',   'CHIEU', '2026-01-01 00:00:00', '2027-01-01 00:00:00',  80000, 1, 1),
(9,  '3D',   'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00', 120000, 1, 1),
(10, 'IMAX', 'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00', 180000, 1, 1),
(11, 'IMAX', 'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00', 200000, 2, 1),
(12, '4DX',  'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00', 190000, 1, 1),
(13, '4DX',  'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00', 210000, 2, 1),
-- vé người cao tuổi và thành viên U22: chỉ áp dụng ghế thường, phim 2D
(14, '2D',   'SANG',  '2026-01-01 00:00:00', '2027-01-01 00:00:00',  45000, 1, 4),
(15, '2D',   'CHIEU', '2026-01-01 00:00:00', '2027-01-01 00:00:00',  55000, 1, 4),
(16, '2D',   'CHIEU', '2026-01-01 00:00:00', '2027-01-01 00:00:00',  60000, 1, 5),
(17, '2D',   'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00',  70000, 1, 5);

-- ---------------------------------------------------------------------
-- SẢN PHẨM
-- ---------------------------------------------------------------------
INSERT INTO PRODUCT (MaSanPham, Ten, MoTa, DonGia, DangBan) VALUES
(1, 'Bắp rang bơ (M)',     'Bắp rang vị bơ cỡ vừa',              59000, TRUE),
(2, 'Bắp caramel (M)',     'Bắp rang vị caramel cỡ vừa',         69000, TRUE),
(3, 'Nước ngọt (L)',       'Nước ngọt có ga ly 32oz',            39000, TRUE),
(4, 'Combo Solo',          '1 bắp rang bơ (M) + 1 nước ngọt (L)', 89000, TRUE),
(5, 'Combo Couple',        '1 bắp caramel (L) + 2 nước ngọt (L)', 119000, TRUE),
(6, 'Snack khoai tây',     'Gói snack khoai tây 50g',            35000, FALSE);

-- ---------------------------------------------------------------------
-- VOUCHER
-- ---------------------------------------------------------------------
INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES
('GIAM20K',    'SO_TIEN',   20000, 100000, 500,  '2026-10-01 00:00:00', '2026-12-31 23:59:59', 1),
('VIP10',      'PHAN_TRAM', 10,    300000, 100,  '2026-10-01 00:00:00', '2026-12-31 23:59:59', 2),
('SINHNHAT50', 'PHAN_TRAM', 50,    0,      NULL, '2026-01-01 00:00:00', '2026-12-31 23:59:59', 1),
('TET2027',    'SO_TIEN',   50000, 200000, 1000, '2027-01-15 00:00:00', '2027-02-15 23:59:59', 2),
('THANHVIENMOI','SO_TIEN',  30000, 150000, 300,  '2026-10-01 00:00:00', '2026-12-31 23:59:59', 21);

-- TET2027 không gắn hạng nào -> áp dụng cho mọi khách; THANHVIENMOI chỉ cho hạng MEMBER
INSERT INTO TIER_VOUCHER (MaHang, MaVoucher) VALUES
(1, 'GIAM20K'), (2, 'GIAM20K'), (3, 'GIAM20K'), (4, 'GIAM20K'), (5, 'GIAM20K'),
(2, 'VIP10'),   (3, 'VIP10'),   (4, 'VIP10'),   (5, 'VIP10'),
(3, 'SINHNHAT50'), (4, 'SINHNHAT50'), (5, 'SINHNHAT50'),
(1, 'THANHVIENMOI');

-- ---------------------------------------------------------------------
-- BOOKING
--  1  ONLINE   KH11  suất 1  C3,C4 VIP IMAX     400.000 + Combo Solo 89.000           = 489.000
--  2  ONLINE   KH12  suất 1  A5 thường IMAX     180.000 - GIAM20K 20.000              = 160.000 (lần 1 ZaloPay lỗi)
--  3  TAI_QUAY NV4   suất 2  B1 NL + B2 HSSV    170.000 + bắp 59.000 + nước 39.000    = 268.000 (khách lẻ)
--  4  TAI_QUAY NV4   suất 2  D1 ghế đôi         220.000 - 20 điểm (20.000)            = 200.000 (KH13)
--  5  ONLINE   KH14  suất 3  C1,C2 VIP 4DX      420.000 + Combo Couple 119.000 - 10%  = 485.100
--  6  ONLINE   KH15  suất 6  C5,C6 đang giữ     400.000 (chờ thanh toán)
--  7  ONLINE   KH16  suất 6  hết hạn giữ, ghế đã giải phóng (RB7)
--  8  ONLINE   KH11  suất 8  B3,B4              190.000 - 10 điểm (10.000)            = 180.000
--  9  TAI_QUAY NV7   suất 7  A1 3D              120.000 (khách lẻ)
-- 10  ONLINE   KH17  suất 4  A1 NL + A2 trẻ em  125.000
-- 11  ONLINE   KH18  suất 9  suất bị hủy -> đơn hủy
-- 12  ONLINE   KH16  suất 2  A3,A4              190.000 - GIAM20K 20.000              = 170.000
-- 13  ONLINE   KH18  suất 1  A1 thường IMAX     180.000 + bắp caramel 69.000 - THANHVIENMOI 30.000 = 219.000
-- 14  ONLINE   KH17  suất 7  B3,B4 3D           240.000 + Combo Couple 119.000 - VIP10 10% = 323.100
-- ---------------------------------------------------------------------
INSERT INTO BOOKING (MaDon, MaDatVe, TrangThai, KenhBan, ThoiDiemTao, HanGiuCho, SoDiemSuDung, MaSuatChieu, MaTKKhachHang, MaTKNhanVienLap) VALUES
(1,  'BK20261030001', 'DA_THANH_TOAN',  'ONLINE',   '2026-10-30 14:00:00', '2026-10-30 14:10:00', 0,  1, 11,   NULL),
(2,  'BK20261031001', 'DA_THANH_TOAN',  'ONLINE',   '2026-10-31 09:08:00', '2026-10-31 09:18:00', 0,  1, 12,   NULL),
(3,  'BK20261102001', 'DA_THANH_TOAN',  'TAI_QUAY', '2026-11-02 17:35:00', '2026-11-02 17:45:00', 0,  2, NULL, 4),
(4,  'BK20261102002', 'DA_THANH_TOAN',  'TAI_QUAY', '2026-11-02 17:42:00', '2026-11-02 17:52:00', 20, 2, 13,   4),
(5,  'BK20261102003', 'DA_THANH_TOAN',  'ONLINE',   '2026-11-02 20:55:00', '2026-11-02 21:05:00', 0,  3, 14,   NULL),
(6,  'BK20261106001', 'CHO_THANH_TOAN', 'ONLINE',   '2026-11-06 10:20:00', '2026-11-06 10:30:00', 0,  6, 15,   NULL),
(7,  'BK20261105001', 'HET_HAN',        'ONLINE',   '2026-11-05 22:00:00', '2026-11-05 22:10:00', 0,  6, 16,   NULL),
(8,  'BK20261105002', 'DA_THANH_TOAN',  'ONLINE',   '2026-11-05 08:30:00', '2026-11-05 08:40:00', 10, 8, 11,   NULL),
(9,  'BK20261106002', 'DA_THANH_TOAN',  'TAI_QUAY', '2026-11-06 09:15:00', '2026-11-06 09:25:00', 0,  7, NULL, 7),
(10, 'BK20261104001', 'DA_THANH_TOAN',  'ONLINE',   '2026-11-04 21:00:00', '2026-11-04 21:10:00', 0,  4, 17,   NULL),
(11, 'BK20261103001', 'HUY',            'ONLINE',   '2026-11-03 10:00:00', '2026-11-03 10:10:00', 0,  9, 18,   NULL),
(12, 'BK20261101001', 'DA_THANH_TOAN',  'ONLINE',   '2026-11-01 15:00:00', '2026-11-01 15:10:00', 0,  2, 16,   NULL),
(13, 'BK20261031002', 'DA_THANH_TOAN',  'ONLINE',   '2026-10-31 10:00:00', '2026-10-31 10:10:00', 0,  1, 18,   NULL),
(14, 'BK20261106003', 'DA_THANH_TOAN',  'ONLINE',   '2026-11-06 09:40:00', '2026-11-06 09:50:00', 0,  7, 17,   NULL);

-- Cập nhật trạng thái ghế theo các đơn (RB14)
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 1
 WHERE MaSuatChieu = 1 AND KyHieuHang = 'C' AND SoGhe IN (3, 4);
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 2
 WHERE MaSuatChieu = 1 AND KyHieuHang = 'A' AND SoGhe = 5;
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 3
 WHERE MaSuatChieu = 2 AND KyHieuHang = 'B' AND SoGhe IN (1, 2);
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 4
 WHERE MaSuatChieu = 2 AND KyHieuHang = 'D' AND SoGhe = 1;
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 5
 WHERE MaSuatChieu = 3 AND KyHieuHang = 'C' AND SoGhe IN (1, 2);
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DANG_GIU', MaDon = 6, ThoiDiemHetHanGiu = '2026-11-06 10:30:00'
 WHERE MaSuatChieu = 6 AND KyHieuHang = 'C' AND SoGhe IN (5, 6);
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 8
 WHERE MaSuatChieu = 8 AND KyHieuHang = 'B' AND SoGhe IN (3, 4);
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 9
 WHERE MaSuatChieu = 7 AND KyHieuHang = 'A' AND SoGhe = 1;
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 10
 WHERE MaSuatChieu = 4 AND KyHieuHang = 'A' AND SoGhe IN (1, 2);
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 12
 WHERE MaSuatChieu = 2 AND KyHieuHang = 'A' AND SoGhe IN (3, 4);
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 13
 WHERE MaSuatChieu = 1 AND KyHieuHang = 'A' AND SoGhe = 1;
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 14
 WHERE MaSuatChieu = 7 AND KyHieuHang = 'B' AND SoGhe IN (3, 4);

INSERT INTO BOOKING_PRODUCT (MaDon, MaSanPham, SoLuong, DonGia) VALUES
(1, 4, 1, 89000),
(3, 1, 1, 59000),
(3, 3, 1, 39000),
(5, 5, 1, 119000),
(13, 2, 1, 69000),
(14, 5, 1, 119000);

INSERT INTO BOOKING_VOUCHER (MaDon, MaVoucher, SoTienGiam) VALUES
(2, 'GIAM20K', 20000),
(5, 'VIP10',   53900),
(12, 'GIAM20K',      20000),
(13, 'THANHVIENMOI', 30000),
(14, 'VIP10',        35900);

INSERT INTO PAYMENT (MaGiaoDich, PhuongThuc, SoTien, TrangThai, ThoiDiemXuLy, MaGiaoDichCongThanhToan, MaDon) VALUES
(1,  'MOMO',     489000, 'THANH_CONG', '2026-10-30 14:05:00', 'MOMO-20261030-0001',  1),
(2,  'ZALOPAY',  160000, 'THAT_BAI',   '2026-10-31 09:12:00', 'ZLP-20261031-0001',   2),
(3,  'VNPAY',    160000, 'THANH_CONG', '2026-10-31 09:15:00', 'VNP-20261031-0001',   2),
(4,  'TIEN_MAT', 268000, 'THANH_CONG', '2026-11-02 17:40:00', NULL,                  3),
(5,  'THE',      200000, 'THANH_CONG', '2026-11-02 17:46:00', 'POS-20261102-0001',   4),
(6,  'MOMO',     485100, 'THANH_CONG', '2026-11-02 21:00:00', 'MOMO-20261102-0002',  5),
(7,  'MOMO',     400000, 'DANG_XU_LY', '2026-11-06 10:22:00', 'MOMO-20261106-0001',  6),
(8,  'ZALOPAY',  400000, 'THAT_BAI',   '2026-11-05 22:05:00', 'ZLP-20261105-0001',   7),
(9,  'VNPAY',    180000, 'THANH_CONG', '2026-11-05 08:35:00', 'VNP-20261105-0001',   8),
(10, 'TIEN_MAT', 120000, 'THANH_CONG', '2026-11-06 09:20:00', NULL,                  9),
(11, 'MOMO',     125000, 'THANH_CONG', '2026-11-04 21:04:00', 'MOMO-20261104-0001', 10),
(12, 'ZALOPAY',  170000, 'THANH_CONG', '2026-11-01 15:04:00', 'ZLP-20261101-0001',  12),
(13, 'VNPAY',    219000, 'THANH_CONG', '2026-10-31 10:05:00', 'VNP-20261031-0002',  13),
(14, 'MOMO',     323100, 'THANH_CONG', '2026-11-06 09:45:00', 'MOMO-20261106-0002', 14);

-- ---------------------------------------------------------------------
-- TICKET (chỉ phát hành cho đơn DA_THANH_TOAN; DonGia khớp PRICE_RULE)
-- ---------------------------------------------------------------------
INSERT INTO TICKET (MaVe, MaQR, DonGia, TrangThai, ThoiDiemSoat, MaTKNhanVienSoat, MaDon, MaLoaiVe, MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES
(1,  'QR-1-1-2-C3-0001', 200000, 'DA_SU_DUNG',   '2026-11-01 18:45:00', 5,    1,  1, 1, 1, 2, 'C', 3),
(2,  'QR-1-1-2-C4-0002', 200000, 'DA_SU_DUNG',   '2026-11-01 18:45:00', 5,    1,  1, 1, 1, 2, 'C', 4),
(3,  'QR-1-1-2-A5-0003', 180000, 'DA_SU_DUNG',   '2026-11-01 18:50:00', 5,    2,  1, 1, 1, 2, 'A', 5),
(4,  'QR-2-1-1-B1-0004',  95000, 'DA_SU_DUNG',   '2026-11-02 17:50:00', 5,    3,  1, 2, 1, 1, 'B', 1),
(5,  'QR-2-1-1-B2-0005',  75000, 'DA_SU_DUNG',   '2026-11-02 17:50:00', 5,    3,  2, 2, 1, 1, 'B', 2),
(6,  'QR-2-1-1-D1-0006', 220000, 'DA_SU_DUNG',   '2026-11-02 17:55:00', 5,    4,  1, 2, 1, 1, 'D', 1),
(7,  'QR-3-2-2-C1-0007', 210000, 'DA_SU_DUNG',   '2026-11-03 19:50:00', 8,    5,  1, 3, 2, 2, 'C', 1),
(8,  'QR-3-2-2-C2-0008', 210000, 'CHUA_SU_DUNG', NULL,                  NULL, 5,  1, 3, 2, 2, 'C', 2),
(9,  'QR-8-3-1-B3-0009',  95000, 'CHUA_SU_DUNG', NULL,                  NULL, 8,  1, 8, 3, 1, 'B', 3),
(10, 'QR-8-3-1-B4-0010',  95000, 'CHUA_SU_DUNG', NULL,                  NULL, 8,  1, 8, 3, 1, 'B', 4),
(11, 'QR-7-2-1-A1-0011', 120000, 'CHUA_SU_DUNG', NULL,                  NULL, 9,  1, 7, 2, 1, 'A', 1),
(12, 'QR-4-1-1-A1-0012',  70000, 'CHUA_SU_DUNG', NULL,                  NULL, 10, 1, 4, 1, 1, 'A', 1),
(13, 'QR-4-1-1-A2-0013',  55000, 'CHUA_SU_DUNG', NULL,                  NULL, 10, 3, 4, 1, 1, 'A', 2),
(14, 'QR-2-1-1-A3-0014',  95000, 'DA_SU_DUNG',   '2026-11-02 17:52:00', 5,    12, 1, 2, 1, 1, 'A', 3),
(15, 'QR-2-1-1-A4-0015',  95000, 'DA_SU_DUNG',   '2026-11-02 17:52:00', 5,    12, 1, 2, 1, 1, 'A', 4),
(16, 'QR-1-1-2-A1-0016', 180000, 'DA_SU_DUNG',   '2026-11-01 18:48:00', 5,    13, 1, 1, 1, 2, 'A', 1),
(17, 'QR-7-2-1-B3-0017', 120000, 'CHUA_SU_DUNG', NULL,                  NULL, 14, 1, 7, 2, 1, 'B', 3),
(18, 'QR-7-2-1-B4-0018', 120000, 'CHUA_SU_DUNG', NULL,                  NULL, 14, 1, 7, 2, 1, 'B', 4);

-- ---------------------------------------------------------------------
-- POINT_HISTORY  (1 điểm = 1.000đ; điểm tích = tiền thanh toán x tỷ lệ hạng / 1000)
-- ---------------------------------------------------------------------
INSERT INTO POINT_HISTORY (MaTKKhachHang, SoThuTu, ThoiDiemPhatSinh, LoaiBienDong, SoDiemThayDoi, MaDon) VALUES
(11, 1, '2026-10-30 14:05:00', 'TICH',       34,  1),    -- 489.000 x 7%
(11, 2, '2026-11-05 08:35:00', 'TIEU',       -10, 8),
(11, 3, '2026-11-05 08:35:00', 'TICH',       12,  8),    -- 180.000 x 7%
(12, 1, '2026-10-31 09:15:00', 'TICH',       8,   2),    -- 160.000 x 5%
(13, 1, '2026-10-20 10:05:00', 'DIEU_CHINH', 50,  NULL), -- quà đăng ký thành viên
(13, 2, '2026-11-02 17:46:00', 'TIEU',       -20, 4),
(13, 3, '2026-11-02 17:46:00', 'TICH',       10,  4),    -- 200.000 x 5%
(14, 1, '2026-11-02 21:00:00', 'TICH',       48,  5),    -- 485.100 x 10%
(17, 1, '2026-11-04 21:04:00', 'TICH',       8,   10),   -- 125.000 x 7%
(19, 1, '2026-09-15 15:00:00', 'DIEU_CHINH', 100, NULL), -- bồi thường sự cố
(16, 1, '2026-11-01 15:04:00', 'TICH',       8,   12),   -- 170.000 x 5%
(18, 1, '2026-10-31 10:05:00', 'TICH',       10,  13),   -- 219.000 x 5%
(17, 2, '2026-11-06 09:45:00', 'TICH',       22,  14);   -- 323.100 x 7%

-- ---------------------------------------------------------------------
-- REVIEW (RB12: khách chỉ review phim có vé đã soát)
-- ---------------------------------------------------------------------
INSERT INTO REVIEW (MaTKKhachHang, MaPhim, SoSao, BinhLuan, ThoiDiemDanhGia, TrangThaiHienThi) VALUES
(11, 2, 5, 'Xem IMAX quá đã, nhạc phim nổi da gà.',          '2026-11-02 08:00:00', 'HIEN'),
(12, 2, 4, 'Phim hay nhưng hơi dài.',                        '2026-11-02 12:30:00', 'HIEN'),
(13, 3, 5, 'Kịch bản xuất sắc, cái kết bất ngờ.',            '2026-11-03 09:00:00', 'HIEN'),
(14, 6, 4, 'Ghế 4DX rung hơi mạnh nhưng trải nghiệm tốt.',   '2026-11-04 10:15:00', 'CHO_DUYET'),
(16, 3, 4, 'Phim nhiều tầng nghĩa, xem xong vẫn còn suy nghĩ.', '2026-11-03 08:30:00', 'HIEN'),
(18, 2, 2, 'Bình luận chứa liên kết quảng cáo, đã bị ẩn.',     '2026-11-02 22:00:00', 'AN');

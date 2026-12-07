-- Bổ sung dữ liệu mẫu (chỉ các dòng mới so với 02_seed.sql bản cũ). Chạy trong một giao dịch;
-- mysql client dừng ở lỗi đầu tiên, COMMIT không chạy nên mọi thay đổi bị hủy.
SET NAMES utf8mb4;
USE cgv_db;
START TRANSACTION;

INSERT INTO MEMBERSHIP_TIER (MaHang, TenHang, NguongChiTieu, TyLeTichDiem, QuyenLoi) VALUES
(4, 'PLATINUM', 15000000, 12.00, 'Tích 12% giá trị đơn; 4 vé miễn phí mỗi năm; miễn phí đổi suất trước giờ chiếu'),
(5, 'DIAMOND',  25000000, 15.00, 'Tích 15% giá trị đơn; 6 vé miễn phí mỗi năm; phòng chờ riêng và quầy ưu tiên');

INSERT INTO USER_ACCOUNT (MaTaiKhoan, Email, SoDienThoai, MatKhauBam, Ho, TenDem, Ten, LoaiTaiKhoan, TrangThai, ThoiDiemTao) VALUES
(21, 'admin.hoa@cgvdemo.vn',     '0901000021', SHA2('123456',256), 'Nguyễn', 'Thị',   'Hoa',   'ADMIN',    'HOAT_DONG', '2026-03-15 08:00:00'),
(22, 'admin.duc@cgvdemo.vn',     '0901000022', SHA2('123456',256), 'Phan',   'Minh',  'Đức',   'ADMIN',    'HOAT_DONG', '2026-06-01 08:00:00'),
(23, 'admin.vy@cgvdemo.vn',      '0901000023', SHA2('123456',256), 'Trương', 'Tường', 'Vy',    'ADMIN',    'KHOA',      '2026-02-01 08:00:00'),
(24, 'nv.phuc@cgvdemo.vn',       '0902000024', SHA2('123456',256), 'Lâm',    'Hoàng', 'Phúc',  'STAFF',    'HOAT_DONG', '2026-10-15 09:00:00'),
(25, 'nv.yen@cgvdemo.vn',        '0902000025', SHA2('123456',256), 'Mai',    'Hải',   'Yến',   'STAFF',    'HOAT_DONG', '2026-10-20 09:00:00');

INSERT INTO ADMIN (MaTaiKhoan, CapQuyen) VALUES (21, 2), (22, 1), (23, 1);

SET FOREIGN_KEY_CHECKS = 0;
INSERT INTO CINEMA (MaRap, Ten, SoDienThoai, SoNha, Duong, PhuongXa, QuanHuyen, TinhThanhPho, MaTKQuanLy, NgayBatDauQuanLy) VALUES
(4, 'CGV Crescent Mall',    '02839360004', '101', 'Tôn Dật Tiên', 'Tân Phú',    'Quận 7',  'TP. Hồ Chí Minh', 24, '2026-11-01'),
(5, 'CGV Vincom Đà Nẵng',   '02363936005', '910A','Ngô Quyền',    'An Hải Bắc', 'Sơn Trà', 'Đà Nẵng',         25, '2026-11-01');
INSERT INTO STAFF (MaTaiKhoan, MaNhanVien, ChucVu, NgayVaoLam, MaRap, MaTKGiamSat) VALUES
(24, 'NV009', 'Quản lý rạp', '2026-10-15', 4, NULL),
(25, 'NV010', 'Quản lý rạp', '2026-10-20', 5, NULL);
SET FOREIGN_KEY_CHECKS = 1;

INSERT INTO SEAT_TYPE (MaLoaiGhe, TenLoaiGhe) VALUES (4, 'Ghế nằm'), (5, 'Ghế cho người khuyết tật');
INSERT INTO TICKET_TYPE (MaLoaiVe, TenLoaiVe) VALUES (4, 'Người cao tuổi'), (5, 'Thành viên U22');

INSERT INTO PRICE_RULE (MaQuyTac, DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe) VALUES
(14, '2D', 'SANG',  '2026-01-01 00:00:00', '2027-01-01 00:00:00', 45000, 1, 4),
(15, '2D', 'CHIEU', '2026-01-01 00:00:00', '2027-01-01 00:00:00', 55000, 1, 4),
(16, '2D', 'CHIEU', '2026-01-01 00:00:00', '2027-01-01 00:00:00', 60000, 1, 5),
(17, '2D', 'TOI',   '2026-01-01 00:00:00', '2027-01-01 00:00:00', 70000, 1, 5);

INSERT INTO VOUCHER (MaVoucher, HinhThucGiamGia, MucGiam, GiaTriDonToiThieu, GioiHanSoLanDung, NgayBatDau, NgayKetThuc, MaTKAdminTao) VALUES
('THANHVIENMOI', 'SO_TIEN', 30000, 150000, 300, '2026-10-01 00:00:00', '2026-12-31 23:59:59', 21);

INSERT INTO TIER_VOUCHER (MaHang, MaVoucher) VALUES
(4, 'GIAM20K'), (5, 'GIAM20K'), (4, 'VIP10'), (5, 'VIP10'),
(4, 'SINHNHAT50'), (5, 'SINHNHAT50'), (1, 'THANHVIENMOI');

INSERT INTO BOOKING (MaDon, MaDatVe, TrangThai, KenhBan, ThoiDiemTao, HanGiuCho, SoDiemSuDung, MaSuatChieu, MaTKKhachHang, MaTKNhanVienLap) VALUES
(12, 'BK20261101001', 'DA_THANH_TOAN', 'ONLINE', '2026-11-01 15:00:00', '2026-11-01 15:10:00', 0, 2, 16, NULL),
(13, 'BK20261031002', 'DA_THANH_TOAN', 'ONLINE', '2026-10-31 10:00:00', '2026-10-31 10:10:00', 0, 1, 18, NULL),
(14, 'BK20261106003', 'DA_THANH_TOAN', 'ONLINE', '2026-11-06 09:40:00', '2026-11-06 09:50:00', 0, 7, 17, NULL);

UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 12
 WHERE MaSuatChieu = 2 AND KyHieuHang = 'A' AND SoGhe IN (3, 4) AND TrangThaiGhe = 'TRONG';
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 13
 WHERE MaSuatChieu = 1 AND KyHieuHang = 'A' AND SoGhe = 1 AND TrangThaiGhe = 'TRONG';
UPDATE SHOWTIME_SEAT SET TrangThaiGhe = 'DA_DAT', MaDon = 14
 WHERE MaSuatChieu = 7 AND KyHieuHang = 'B' AND SoGhe IN (3, 4) AND TrangThaiGhe = 'TRONG';

INSERT INTO BOOKING_PRODUCT (MaDon, MaSanPham, SoLuong, DonGia) VALUES
(13, 2, 1, 69000),
(14, 5, 1, 119000);

INSERT INTO BOOKING_VOUCHER (MaDon, MaVoucher, SoTienGiam) VALUES
(12, 'GIAM20K',      20000),
(13, 'THANHVIENMOI', 30000),
(14, 'VIP10',        35900);

INSERT INTO PAYMENT (MaGiaoDich, PhuongThuc, SoTien, TrangThai, ThoiDiemXuLy, MaGiaoDichCongThanhToan, MaDon) VALUES
(12, 'ZALOPAY', 170000, 'THANH_CONG', '2026-11-01 15:04:00', 'ZLP-20261101-0001',  12),
(13, 'VNPAY',   219000, 'THANH_CONG', '2026-10-31 10:05:00', 'VNP-20261031-0002',  13),
(14, 'MOMO',    323100, 'THANH_CONG', '2026-11-06 09:45:00', 'MOMO-20261106-0002', 14);

INSERT INTO TICKET (MaVe, MaQR, DonGia, TrangThai, ThoiDiemSoat, MaTKNhanVienSoat, MaDon, MaLoaiVe, MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe) VALUES
(14, 'QR-2-1-1-A3-0014',  95000, 'DA_SU_DUNG',   '2026-11-02 17:52:00', 5,    12, 1, 2, 1, 1, 'A', 3),
(15, 'QR-2-1-1-A4-0015',  95000, 'DA_SU_DUNG',   '2026-11-02 17:52:00', 5,    12, 1, 2, 1, 1, 'A', 4),
(16, 'QR-1-1-2-A1-0016', 180000, 'DA_SU_DUNG',   '2026-11-01 18:48:00', 5,    13, 1, 1, 1, 2, 'A', 1),
(17, 'QR-7-2-1-B3-0017', 120000, 'CHUA_SU_DUNG', NULL,                  NULL, 14, 1, 7, 2, 1, 'B', 3),
(18, 'QR-7-2-1-B4-0018', 120000, 'CHUA_SU_DUNG', NULL,                  NULL, 14, 1, 7, 2, 1, 'B', 4);

INSERT INTO POINT_HISTORY (MaTKKhachHang, SoThuTu, ThoiDiemPhatSinh, LoaiBienDong, SoDiemThayDoi, MaDon) VALUES
(16, 1, '2026-11-01 15:04:00', 'TICH', 8,  12),
(18, 1, '2026-10-31 10:05:00', 'TICH', 10, 13),
(17, 2, '2026-11-06 09:45:00', 'TICH', 22, 14);

INSERT INTO REVIEW (MaTKKhachHang, MaPhim, SoSao, BinhLuan, ThoiDiemDanhGia, TrangThaiHienThi) VALUES
(16, 3, 4, 'Phim nhiều tầng nghĩa, xem xong vẫn còn suy nghĩ.', '2026-11-03 08:30:00', 'HIEN'),
(18, 2, 2, 'Bình luận chứa liên kết quảng cáo, đã bị ẩn.',     '2026-11-02 22:00:00', 'AN');

-- Kiểm tra: ghế vừa đặt phải đúng 5 dòng; nếu không, dừng trước COMMIT
SET @ok = (SELECT COUNT(*) FROM SHOWTIME_SEAT WHERE MaDon IN (12, 13, 14) AND TrangThaiGhe = 'DA_DAT');
SELECT IF(@ok = 5, 'ghe OK', (SELECT NULL FROM USER_ACCOUNT)) AS kiem_tra_ghe;

COMMIT;

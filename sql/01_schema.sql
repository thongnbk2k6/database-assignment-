SET NAMES utf8mb4;

DROP DATABASE IF EXISTS cgv_db;
CREATE DATABASE cgv_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE cgv_db;

CREATE TABLE MEMBERSHIP_TIER (
    MaHang          INT            AUTO_INCREMENT PRIMARY KEY,
    TenHang         VARCHAR(50)    NOT NULL UNIQUE,
    NguongChiTieu   DECIMAL(12,0)  NOT NULL DEFAULT 0,
    TyLeTichDiem    DECIMAL(5,2)   NOT NULL,
    QuyenLoi        TEXT,
    CONSTRAINT chk_tier_nguong CHECK (NguongChiTieu >= 0),
    CONSTRAINT chk_tier_tyle   CHECK (TyLeTichDiem >= 0 AND TyLeTichDiem <= 100)
);

CREATE TABLE USER_ACCOUNT (
    MaTaiKhoan      INT            AUTO_INCREMENT PRIMARY KEY,
    Email           VARCHAR(100)   NOT NULL UNIQUE,
    SoDienThoai     VARCHAR(15)    NOT NULL,
    MatKhauBam      VARCHAR(255)   NOT NULL,
    Ho              VARCHAR(50)    NOT NULL,
    TenDem          VARCHAR(50),
    Ten             VARCHAR(50)    NOT NULL,
    LoaiTaiKhoan    VARCHAR(10)    NOT NULL,
    TrangThai       VARCHAR(10)    NOT NULL DEFAULT 'HOAT_DONG',
    ThoiDiemTao     DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_user_loai      CHECK (LoaiTaiKhoan IN ('CUSTOMER','STAFF','ADMIN')),
    CONSTRAINT chk_user_trangthai CHECK (TrangThai IN ('HOAT_DONG','KHOA'))
);

CREATE TABLE CUSTOMER (
    MaTaiKhoan      INT            PRIMARY KEY,
    GioiTinh        VARCHAR(4),
    NgaySinh        DATE,
    MaHang          INT            NOT NULL,
    CONSTRAINT fk_customer_user FOREIGN KEY (MaTaiKhoan) REFERENCES USER_ACCOUNT(MaTaiKhoan) ON DELETE CASCADE,
    CONSTRAINT fk_customer_tier FOREIGN KEY (MaHang)     REFERENCES MEMBERSHIP_TIER(MaHang),
    CONSTRAINT chk_customer_gt  CHECK (GioiTinh IN ('NAM','NU','KHAC'))
);

CREATE TABLE ADMIN (
    MaTaiKhoan      INT            PRIMARY KEY,
    CapQuyen        TINYINT        NOT NULL DEFAULT 1,
    CONSTRAINT fk_admin_user FOREIGN KEY (MaTaiKhoan) REFERENCES USER_ACCOUNT(MaTaiKhoan) ON DELETE CASCADE,
    CONSTRAINT chk_admin_cap CHECK (CapQuyen BETWEEN 1 AND 3)
);

CREATE TABLE CINEMA (
    MaRap             INT           AUTO_INCREMENT PRIMARY KEY,
    Ten               VARCHAR(100)  NOT NULL UNIQUE,
    SoDienThoai       VARCHAR(15)   NOT NULL,
    SoNha             VARCHAR(50)   NOT NULL,
    Duong             VARCHAR(100)  NOT NULL,
    PhuongXa          VARCHAR(100)  NOT NULL,
    QuanHuyen         VARCHAR(100)  NOT NULL,
    TinhThanhPho      VARCHAR(100)  NOT NULL,
    MaTKQuanLy        INT           NOT NULL UNIQUE,
    NgayBatDauQuanLy  DATE          NOT NULL
);

CREATE TABLE STAFF (
    MaTaiKhoan      INT            PRIMARY KEY,
    MaNhanVien      VARCHAR(20)    NOT NULL UNIQUE,
    ChucVu          VARCHAR(50)    NOT NULL,
    NgayVaoLam      DATE           NOT NULL,
    MaRap           INT            NOT NULL,
    MaTKGiamSat     INT,
    UNIQUE KEY uq_staff_rap (MaTaiKhoan, MaRap),
    CONSTRAINT fk_staff_user   FOREIGN KEY (MaTaiKhoan) REFERENCES USER_ACCOUNT(MaTaiKhoan),
    CONSTRAINT fk_staff_cinema FOREIGN KEY (MaRap)      REFERENCES CINEMA(MaRap),
    CONSTRAINT fk_staff_giamsat FOREIGN KEY (MaTKGiamSat, MaRap) REFERENCES STAFF(MaTaiKhoan, MaRap),
    CONSTRAINT chk_staff_giamsat CHECK (MaTKGiamSat IS NULL OR MaTKGiamSat <> MaTaiKhoan)
);

ALTER TABLE CINEMA
    ADD CONSTRAINT fk_cinema_quanly FOREIGN KEY (MaTKQuanLy, MaRap) REFERENCES STAFF(MaTaiKhoan, MaRap);

CREATE TABLE MOVIE (
    MaPhim          INT            AUTO_INCREMENT PRIMARY KEY,
    TenPhim         VARCHAR(200)   NOT NULL,
    ThoiLuong       INT            NOT NULL,
    NgayKhoiChieu   DATE           NOT NULL,
    NgonNgu         VARCHAR(50)    NOT NULL,
    NoiDungTomTat   TEXT,
    Trailer         VARCHAR(255),
    Poster          VARCHAR(255),
    GioiHanDoTuoi   VARCHAR(3)     NOT NULL DEFAULT 'P',
    TrangThaiChieu  VARCHAR(12)    NOT NULL DEFAULT 'SAP_CHIEU',
    DaoDien         VARCHAR(100),
    CONSTRAINT chk_movie_thoiluong CHECK (ThoiLuong > 0),
    CONSTRAINT chk_movie_tuoi      CHECK (GioiHanDoTuoi IN ('P','K','T13','T16','T18')),
    CONSTRAINT chk_movie_trangthai CHECK (TrangThaiChieu IN ('SAP_CHIEU','DANG_CHIEU','NGUNG_CHIEU'))
);

CREATE TABLE GENRE (
    MaTheLoai       INT            AUTO_INCREMENT PRIMARY KEY,
    TenTheLoai      VARCHAR(50)    NOT NULL UNIQUE
);

CREATE TABLE MOVIE_GENRE (
    MaPhim          INT            NOT NULL,
    MaTheLoai       INT            NOT NULL,
    PRIMARY KEY (MaPhim, MaTheLoai),
    CONSTRAINT fk_mg_movie FOREIGN KEY (MaPhim)    REFERENCES MOVIE(MaPhim) ON DELETE CASCADE,
    CONSTRAINT fk_mg_genre FOREIGN KEY (MaTheLoai) REFERENCES GENRE(MaTheLoai)
);

CREATE TABLE MOVIE_ACTOR (
    MaPhim          INT            NOT NULL,
    TenDienVien     VARCHAR(100)   NOT NULL,
    PRIMARY KEY (MaPhim, TenDienVien),
    CONSTRAINT fk_ma_movie FOREIGN KEY (MaPhim) REFERENCES MOVIE(MaPhim) ON DELETE CASCADE
);

CREATE TABLE REVIEW (
    MaTKKhachHang     INT          NOT NULL,
    MaPhim            INT          NOT NULL,
    SoSao             TINYINT      NOT NULL,
    BinhLuan          TEXT,
    ThoiDiemDanhGia   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    TrangThaiHienThi  VARCHAR(10)  NOT NULL DEFAULT 'CHO_DUYET',
    PRIMARY KEY (MaTKKhachHang, MaPhim),
    CONSTRAINT fk_review_customer FOREIGN KEY (MaTKKhachHang) REFERENCES CUSTOMER(MaTaiKhoan),
    CONSTRAINT fk_review_movie    FOREIGN KEY (MaPhim)        REFERENCES MOVIE(MaPhim) ON DELETE CASCADE,
    CONSTRAINT chk_review_sao     CHECK (SoSao BETWEEN 1 AND 5),
    CONSTRAINT chk_review_tt      CHECK (TrangThaiHienThi IN ('CHO_DUYET','HIEN','AN'))
);

CREATE TABLE SCREENING_ROOM (
    MaRap           INT            NOT NULL,
    SoPhong         INT            NOT NULL,
    LoaiPhong       VARCHAR(10)    NOT NULL DEFAULT 'THUONG',
    SucChua         INT            NOT NULL DEFAULT 0,
    PRIMARY KEY (MaRap, SoPhong),
    CONSTRAINT fk_room_cinema FOREIGN KEY (MaRap) REFERENCES CINEMA(MaRap) ON DELETE CASCADE,
    CONSTRAINT chk_room_loai  CHECK (LoaiPhong IN ('THUONG','IMAX','4DX')),
    CONSTRAINT chk_room_succhua CHECK (SucChua >= 0)
);

CREATE TABLE SEAT_TYPE (
    MaLoaiGhe       INT            AUTO_INCREMENT PRIMARY KEY,
    TenLoaiGhe      VARCHAR(30)    NOT NULL UNIQUE
);

CREATE TABLE SEAT (
    MaRap           INT            NOT NULL,
    SoPhong         INT            NOT NULL,
    KyHieuHang      CHAR(2)        NOT NULL,
    SoGhe           INT            NOT NULL,
    MaLoaiGhe       INT            NOT NULL,
    PRIMARY KEY (MaRap, SoPhong, KyHieuHang, SoGhe),
    CONSTRAINT fk_seat_room FOREIGN KEY (MaRap, SoPhong) REFERENCES SCREENING_ROOM(MaRap, SoPhong) ON DELETE CASCADE,
    CONSTRAINT fk_seat_type FOREIGN KEY (MaLoaiGhe)      REFERENCES SEAT_TYPE(MaLoaiGhe),
    CONSTRAINT chk_seat_so  CHECK (SoGhe > 0)
);

CREATE TABLE SHOWTIME (
    MaSuatChieu     INT            AUTO_INCREMENT PRIMARY KEY,
    GioBatDau       DATETIME       NOT NULL,
    DinhDangChieu   VARCHAR(5)     NOT NULL,
    TrangThai       VARCHAR(10)    NOT NULL DEFAULT 'MO_BAN',
    MaPhim          INT            NOT NULL,
    MaRap           INT            NOT NULL,
    SoPhong         INT            NOT NULL,
    MaTKAdminTao    INT            NOT NULL,
    UNIQUE KEY uq_showtime_room (MaSuatChieu, MaRap, SoPhong),
    CONSTRAINT fk_showtime_movie FOREIGN KEY (MaPhim)         REFERENCES MOVIE(MaPhim),
    CONSTRAINT fk_showtime_room  FOREIGN KEY (MaRap, SoPhong) REFERENCES SCREENING_ROOM(MaRap, SoPhong),
    CONSTRAINT fk_showtime_admin FOREIGN KEY (MaTKAdminTao)   REFERENCES ADMIN(MaTaiKhoan),
    CONSTRAINT chk_showtime_dd   CHECK (DinhDangChieu IN ('2D','3D','IMAX','4DX')),
    CONSTRAINT chk_showtime_tt   CHECK (TrangThai IN ('MO_BAN','DA_CHIEU','HUY'))
);

CREATE TABLE TICKET_TYPE (
    MaLoaiVe        INT            AUTO_INCREMENT PRIMARY KEY,
    TenLoaiVe       VARCHAR(50)    NOT NULL UNIQUE
);

CREATE TABLE PRICE_RULE (
    MaQuyTac        INT            AUTO_INCREMENT PRIMARY KEY,
    DinhDangChieu   VARCHAR(5)     NOT NULL,
    KhungGio        VARCHAR(5)     NOT NULL,
    HieuLucTu       DATETIME       NOT NULL,
    HieuLucDen      DATETIME       NOT NULL,
    MucGia          DECIMAL(12,0)  NOT NULL,
    MaLoaiGhe       INT            NOT NULL,
    MaLoaiVe        INT            NOT NULL,
    CONSTRAINT fk_price_seattype   FOREIGN KEY (MaLoaiGhe) REFERENCES SEAT_TYPE(MaLoaiGhe),
    CONSTRAINT fk_price_tickettype FOREIGN KEY (MaLoaiVe)  REFERENCES TICKET_TYPE(MaLoaiVe),
    CONSTRAINT chk_price_dd     CHECK (DinhDangChieu IN ('2D','3D','IMAX','4DX')),
    CONSTRAINT chk_price_khung  CHECK (KhungGio IN ('SANG','CHIEU','TOI')),
    CONSTRAINT chk_price_hieuluc CHECK (HieuLucTu < HieuLucDen),
    CONSTRAINT chk_price_gia    CHECK (MucGia > 0)
);

CREATE TABLE BOOKING (
    MaDon            INT           AUTO_INCREMENT PRIMARY KEY,
    MaDatVe          VARCHAR(20)   NOT NULL UNIQUE,
    TrangThai        VARCHAR(15)   NOT NULL DEFAULT 'CHO_THANH_TOAN',
    KenhBan          VARCHAR(10)   NOT NULL,
    ThoiDiemTao      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    HanGiuCho        DATETIME      NOT NULL,
    SoDiemSuDung     INT           NOT NULL DEFAULT 0,
    MaSuatChieu      INT           NOT NULL,
    MaTKKhachHang    INT,
    MaTKNhanVienLap  INT,
    UNIQUE KEY uq_booking_suat (MaDon, MaSuatChieu),
    CONSTRAINT fk_booking_showtime FOREIGN KEY (MaSuatChieu)     REFERENCES SHOWTIME(MaSuatChieu),
    CONSTRAINT fk_booking_customer FOREIGN KEY (MaTKKhachHang)   REFERENCES CUSTOMER(MaTaiKhoan),
    CONSTRAINT fk_booking_staff    FOREIGN KEY (MaTKNhanVienLap) REFERENCES STAFF(MaTaiKhoan),
    CONSTRAINT chk_booking_tt   CHECK (TrangThai IN ('CHO_THANH_TOAN','DA_THANH_TOAN','HET_HAN','HUY')),
    CONSTRAINT chk_booking_kenh CHECK (
        (KenhBan = 'ONLINE'   AND MaTKKhachHang IS NOT NULL AND MaTKNhanVienLap IS NULL) OR
        (KenhBan = 'TAI_QUAY' AND MaTKNhanVienLap IS NOT NULL)),
    CONSTRAINT chk_booking_diem CHECK (SoDiemSuDung >= 0 AND (MaTKKhachHang IS NOT NULL OR SoDiemSuDung = 0)),
    CONSTRAINT chk_booking_han  CHECK (HanGiuCho > ThoiDiemTao)
);

CREATE TABLE SHOWTIME_SEAT (
    MaSuatChieu        INT          NOT NULL,
    MaRap              INT          NOT NULL,
    SoPhong            INT          NOT NULL,
    KyHieuHang         CHAR(2)      NOT NULL,
    SoGhe              INT          NOT NULL,
    TrangThaiGhe       VARCHAR(8)   NOT NULL DEFAULT 'TRONG',
    ThoiDiemHetHanGiu  DATETIME,
    MaDon              INT,
    PRIMARY KEY (MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe),
    CONSTRAINT fk_ss_showtime FOREIGN KEY (MaSuatChieu, MaRap, SoPhong)
        REFERENCES SHOWTIME(MaSuatChieu, MaRap, SoPhong) ON DELETE CASCADE,
    CONSTRAINT fk_ss_seat     FOREIGN KEY (MaRap, SoPhong, KyHieuHang, SoGhe)
        REFERENCES SEAT(MaRap, SoPhong, KyHieuHang, SoGhe),
    CONSTRAINT fk_ss_booking  FOREIGN KEY (MaDon, MaSuatChieu) REFERENCES BOOKING(MaDon, MaSuatChieu),
    CONSTRAINT chk_ss_trangthai CHECK (
        (TrangThaiGhe = 'TRONG'    AND MaDon IS NULL     AND ThoiDiemHetHanGiu IS NULL) OR
        (TrangThaiGhe = 'DANG_GIU' AND MaDon IS NOT NULL AND ThoiDiemHetHanGiu IS NOT NULL) OR
        (TrangThaiGhe = 'DA_DAT'   AND MaDon IS NOT NULL AND ThoiDiemHetHanGiu IS NULL))
);

CREATE TABLE TICKET (
    MaVe              INT           AUTO_INCREMENT PRIMARY KEY,
    MaQR              VARCHAR(64)   NOT NULL UNIQUE,
    DonGia            DECIMAL(12,0) NOT NULL,
    TrangThai         VARCHAR(12)   NOT NULL DEFAULT 'CHUA_SU_DUNG',
    ThoiDiemSoat      DATETIME,
    MaTKNhanVienSoat  INT,
    MaDon             INT           NOT NULL,
    MaLoaiVe          INT           NOT NULL,
    MaSuatChieu       INT           NOT NULL,
    MaRap             INT           NOT NULL,
    SoPhong           INT           NOT NULL,
    KyHieuHang        CHAR(2)       NOT NULL,
    SoGhe             INT           NOT NULL,
    UNIQUE KEY uq_ticket_ghe (MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe),
    CONSTRAINT fk_ticket_ss      FOREIGN KEY (MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe)
        REFERENCES SHOWTIME_SEAT(MaSuatChieu, MaRap, SoPhong, KyHieuHang, SoGhe),
    CONSTRAINT fk_ticket_booking FOREIGN KEY (MaDon, MaSuatChieu) REFERENCES BOOKING(MaDon, MaSuatChieu),
    CONSTRAINT fk_ticket_type    FOREIGN KEY (MaLoaiVe)           REFERENCES TICKET_TYPE(MaLoaiVe),
    CONSTRAINT fk_ticket_staff   FOREIGN KEY (MaTKNhanVienSoat)   REFERENCES STAFF(MaTaiKhoan),
    CONSTRAINT chk_ticket_gia    CHECK (DonGia >= 0),
    CONSTRAINT chk_ticket_tt     CHECK (TrangThai IN ('CHUA_SU_DUNG','DA_SU_DUNG','DA_HUY')),
    CONSTRAINT chk_ticket_soat   CHECK (
        (TrangThai =  'DA_SU_DUNG' AND ThoiDiemSoat IS NOT NULL AND MaTKNhanVienSoat IS NOT NULL) OR
        (TrangThai <> 'DA_SU_DUNG' AND ThoiDiemSoat IS NULL     AND MaTKNhanVienSoat IS NULL))
);

CREATE TABLE PRODUCT (
    MaSanPham       INT            AUTO_INCREMENT PRIMARY KEY,
    Ten             VARCHAR(100)   NOT NULL UNIQUE,
    MoTa            TEXT,
    DonGia          DECIMAL(12,0)  NOT NULL,
    DangBan         BOOLEAN        NOT NULL DEFAULT TRUE,
    CONSTRAINT chk_product_gia CHECK (DonGia >= 0)
);

CREATE TABLE BOOKING_PRODUCT (
    MaDon           INT            NOT NULL,
    MaSanPham       INT            NOT NULL,
    SoLuong         INT            NOT NULL,
    DonGia          DECIMAL(12,0)  NOT NULL,
    PRIMARY KEY (MaDon, MaSanPham),
    CONSTRAINT fk_bp_booking FOREIGN KEY (MaDon)     REFERENCES BOOKING(MaDon) ON DELETE CASCADE,
    CONSTRAINT fk_bp_product FOREIGN KEY (MaSanPham) REFERENCES PRODUCT(MaSanPham),
    CONSTRAINT chk_bp_sl     CHECK (SoLuong > 0),
    CONSTRAINT chk_bp_gia    CHECK (DonGia >= 0)
);

CREATE TABLE PAYMENT (
    MaGiaoDich               INT            AUTO_INCREMENT PRIMARY KEY,
    PhuongThuc               VARCHAR(10)    NOT NULL,
    SoTien                   DECIMAL(12,0)  NOT NULL,
    TrangThai                VARCHAR(10)    NOT NULL DEFAULT 'DANG_XU_LY',
    ThoiDiemXuLy             DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
    MaGiaoDichCongThanhToan  VARCHAR(100)   UNIQUE,
    MaDon                    INT            NOT NULL,
    CONSTRAINT fk_payment_booking FOREIGN KEY (MaDon) REFERENCES BOOKING(MaDon),
    CONSTRAINT chk_payment_pt   CHECK (PhuongThuc IN ('TIEN_MAT','THE','MOMO','ZALOPAY','VNPAY')),
    CONSTRAINT chk_payment_tt   CHECK (TrangThai IN ('DANG_XU_LY','THANH_CONG','THAT_BAI')),
    CONSTRAINT chk_payment_tien CHECK (SoTien > 0),
    CONSTRAINT chk_payment_cong CHECK (PhuongThuc <> 'TIEN_MAT' OR MaGiaoDichCongThanhToan IS NULL)
);
CREATE UNIQUE INDEX uq_payment_thanhcong ON PAYMENT ((IF(TrangThai = 'THANH_CONG', MaDon, NULL)));

CREATE TABLE VOUCHER (
    MaVoucher          VARCHAR(30)    PRIMARY KEY,
    HinhThucGiamGia    VARCHAR(10)    NOT NULL,
    MucGiam            DECIMAL(12,2)  NOT NULL,
    GiaTriDonToiThieu  DECIMAL(12,0)  NOT NULL DEFAULT 0,
    GioiHanSoLanDung   INT,
    NgayBatDau         DATETIME       NOT NULL,
    NgayKetThuc        DATETIME       NOT NULL,
    MaTKAdminTao       INT            NOT NULL,
    CONSTRAINT fk_voucher_admin FOREIGN KEY (MaTKAdminTao) REFERENCES ADMIN(MaTaiKhoan),
    CONSTRAINT chk_voucher_ngay CHECK (NgayKetThuc > NgayBatDau),
    CONSTRAINT chk_voucher_muc  CHECK (
        (HinhThucGiamGia = 'PHAN_TRAM' AND MucGiam > 0 AND MucGiam <= 100) OR
        (HinhThucGiamGia = 'SO_TIEN'   AND MucGiam > 0)),
    CONSTRAINT chk_voucher_min  CHECK (GiaTriDonToiThieu >= 0),
    CONSTRAINT chk_voucher_gh   CHECK (GioiHanSoLanDung IS NULL OR GioiHanSoLanDung > 0)
);

CREATE TABLE TIER_VOUCHER (
    MaHang          INT            NOT NULL,
    MaVoucher       VARCHAR(30)    NOT NULL,
    PRIMARY KEY (MaHang, MaVoucher),
    CONSTRAINT fk_tv_tier    FOREIGN KEY (MaHang)    REFERENCES MEMBERSHIP_TIER(MaHang),
    CONSTRAINT fk_tv_voucher FOREIGN KEY (MaVoucher) REFERENCES VOUCHER(MaVoucher) ON DELETE CASCADE
);

CREATE TABLE BOOKING_VOUCHER (
    MaDon           INT            NOT NULL,
    MaVoucher       VARCHAR(30)    NOT NULL,
    SoTienGiam      DECIMAL(12,0)  NOT NULL,
    PRIMARY KEY (MaDon, MaVoucher),
    CONSTRAINT fk_bv_booking FOREIGN KEY (MaDon)     REFERENCES BOOKING(MaDon) ON DELETE CASCADE,
    CONSTRAINT fk_bv_voucher FOREIGN KEY (MaVoucher) REFERENCES VOUCHER(MaVoucher),
    CONSTRAINT chk_bv_giam   CHECK (SoTienGiam > 0)
);

CREATE TABLE POINT_HISTORY (
    MaTKKhachHang     INT          NOT NULL,
    SoThuTu           INT          NOT NULL,
    ThoiDiemPhatSinh  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    LoaiBienDong      VARCHAR(10)  NOT NULL,
    SoDiemThayDoi     INT          NOT NULL,
    MaDon             INT,
    PRIMARY KEY (MaTKKhachHang, SoThuTu),
    CONSTRAINT fk_ph_customer FOREIGN KEY (MaTKKhachHang) REFERENCES CUSTOMER(MaTaiKhoan) ON DELETE CASCADE,
    CONSTRAINT fk_ph_booking  FOREIGN KEY (MaDon)         REFERENCES BOOKING(MaDon),
    CONSTRAINT chk_ph_loai    CHECK (LoaiBienDong IN ('TICH','TIEU','DIEU_CHINH')),
    CONSTRAINT chk_ph_dau     CHECK (
        (LoaiBienDong = 'TICH' AND SoDiemThayDoi > 0) OR
        (LoaiBienDong = 'TIEU' AND SoDiemThayDoi < 0) OR
        (LoaiBienDong = 'DIEU_CHINH' AND SoDiemThayDoi <> 0))
);

# Đặc tả API Backend & Gợi ý SQL — Cinema Admin (BTL2)

> Tài liệu đặc tả hợp đồng API cho Backend kết nối CSDL và các gợi ý kỹ thuật cho phần SQL.
> Frontend hiện đang chạy với dữ liệu giả lập (mock mode). Khi backend hoàn tất, chỉ cần đặt `VITE_USE_MOCK=false` trong `frontend/.env` để kết nối thật.
> Mã giả lập tham chiếu (luật kiểm tra + dữ liệu trả về mẫu): `frontend/src/mock/MockAdapter.js`, `frontend/src/mock/MockData.json`.

---

## 1. Ánh xạ Giao diện và Đối tượng SQL

| Màn hình | Chức năng | Đối tượng SQL liên kết | Mục tiêu BTL2 |
|---|---|---|---|
| **1. Quản lý phim** | Thêm, sửa, xóa phim | `sp_ThemPhim`, `sp_SuaPhim`, `sp_XoaPhim` | Mục 3.1 & 2.1 |
| **1 & 2. Danh mục & Tìm kiếm** | Tra cứu danh mục, tìm phim & suất | `GENRE`, `CINEMA`, `sp_SearchMovies` | Mục 3.2 & 2.3 |
| **2. Chi tiết suất chiếu** | Tra cứu ma trận giá vé áp dụng | `fn_GiaVeApDung(MaSuatChieu, MaLoaiGhe, MaLoaiVe)` | Mục 3.3 & 2.4 |
| **4. Quy tắc giá vé** | Xem, lọc, thêm, sửa, xóa `PRICE_RULE`; tra giá một suất | `INSERT/UPDATE/DELETE PRICE_RULE` (trigger `trg_PriceRule_BeforeInsert_Overlap`, `trg_PriceRule_BeforeUpdate_Overlap`), `fn_GiaVeApDung` | Mục 2.2.1 & 2.4 |
| **3. Thống kê lấp đầy** | Báo cáo tỷ lệ lấp đầy ghế theo suất | `sp_ThongKeLapDayGhe` (kết hợp `SucChua` từ Trigger) | Mục 3.3, 2.3 & 2.2.2 |

---

## 2. Quy ước chung cho Backend API
- **Endpoint & Port**: Backend lắng nghe tại cổng **4000**, các route bắt đầu bằng `/api/...`. Vite proxy phía Frontend đã cấu hình sẵn chuyển hướng `/api` → `http://localhost:4000`.
- **Định dạng dữ liệu**:
  - Giữ nguyên tên cột theo đúng schema CSDL (`MaPhim`, `TenPhim`, `GioBatDau`, `SucChua`...).
  - Ngày tháng: định dạng chuẩn `YYYY-MM-DD`.
  - Ngày giờ: định dạng chuẩn `YYYY-MM-DD HH:mm:ss` (với thư viện `mysql2`, dùng tùy chọn `dateStrings: true`).
  - Số dạng `DECIMAL` hoặc `SUM` có thể trả về kiểu chuỗi (ví dụ: `"12.50"`), frontend sẽ tự chuyển đổi sang số.
- **Xử lý lỗi**:
  - Các lỗi nghiệp vụ từ SQL ném qua `SIGNAL SQLSTATE '45000'` (mã lỗi MySQL `1644`): Backend trả về HTTP Status **400** kèm body `{ "message": err.sqlMessage }` **nguyên văn tiếng Việt**. Frontend sẽ căn cứ vào nội dung thông báo để highlight đỏ trực tiếp ô nhập trên form (Tên phim, Thời lượng, Thể loại, Ngôn ngữ, Ngày khởi chiếu...).
  - Lỗi không tìm thấy bản ghi: HTTP **404**.
  - Lỗi mất kết nối CSDL: HTTP **503**.

---

## 3. Danh sách API gợi ý cho Backend

| # | Phương thức & Đường dẫn | Lệnh SQL tương ứng | Tham số (Query / Body) | Dữ liệu trả về |
|---|---|---|---|---|
| 1 | `GET /api/genres` | `SELECT MaTheLoai, TenTheLoai FROM GENRE ORDER BY TenTheLoai` | — | `[{MaTheLoai, TenTheLoai}]` |
| 2 | `GET /api/cinemas` | `SELECT MaRap, Ten FROM CINEMA ORDER BY MaRap` | — | `[{MaRap, Ten}]` |
| 3 | `GET /api/movies/options` | `SELECT MaPhim, TenPhim FROM MOVIE ORDER BY TenPhim` | — | `[{MaPhim, TenPhim}]` |
| 4 | `GET /api/movies` | **`CALL sp_SearchMovies(?,?,?,?)`** | `keyword, genreId, cinemaId, date` (thiếu → `NULL`) | Danh sách dòng từ SP: `MaPhim, TenPhim, TheLoai, ThoiLuong, GioiHanDoTuoi, NgonNgu, NgayKhoiChieu, TrangThaiChieu, DaoDien` |
| 5 | `GET /api/movies/:id` | `SELECT * FROM MOVIE` kết hợp bảng trung gian thể loại, diễn viên | — | Chi tiết phim kèm `DsTheLoai: [int]`, `DsDienVien: [string]` |
| 6 | `POST /api/movies` | **`CALL sp_ThemPhim(…12 tham số…, @ma)`** rồi `SELECT @ma AS MaPhim` (cùng connection) | Body JSON theo mục 3.1 | HTTP 201 `{MaPhim}` |
| 7 | `PUT /api/movies/:id` | **`CALL sp_SuaPhim(id, …12 tham số…)`** | Body JSON theo mục 3.1 | HTTP 200 `{MaPhim}` |
| 8 | `DELETE `/api/movies/:id` | **`CALL sp_XoaPhim(id)`** | — | HTTP 200 `{MaPhim}` (lỗi 1644 → 400) |
| 9 | `GET /api/showtimes` | `SELECT` suất chiếu `MO_BAN` JOIN `CINEMA`, `SCREENING_ROOM`, lọc theo rạp và ngày | `cinemaId` (bắt buộc), `date` (bắt buộc) | Danh sách suất chiếu trong ngày tại rạp |
| 10 | `GET /api/showtimes/:id/detail` | Chi tiết suất, sức chứa, đếm trạng thái ghế, gọi **`fn_GiaVeApDung(?,?,?)`** cho mọi cặp loại ghế × loại vé | `at` (mốc thời gian xét ghế đang giữ) | Thông tin suất + ma trận `BangGia:[{MaLoaiGhe, TenLoaiGhe, MaLoaiVe, TenLoaiVe, Gia, Loi}]` |
| 11 | `GET /api/statistics/occupancy` | **`CALL sp_ThongKeLapDayGhe(?,?,?,?,?)`** | `month, year, movieId, minRate, at` | Danh sách suất chiếu kèm `SucChua, SoGheDaBan, SoGheDangGiu, TyLeLapDay` |

| 12 | `GET /api/seat-types` | `SELECT MaLoaiGhe, TenLoaiGhe FROM SEAT_TYPE ORDER BY MaLoaiGhe` | — | `[{MaLoaiGhe, TenLoaiGhe}]` |
| 13 | `GET /api/ticket-types` | `SELECT MaLoaiVe, TenLoaiVe FROM TICKET_TYPE ORDER BY MaLoaiVe` | — | `[{MaLoaiVe, TenLoaiVe}]` |
| 14 | `GET /api/price-rules` | `SELECT` `PRICE_RULE` JOIN `SEAT_TYPE`, `TICKET_TYPE` | `format, timeSlot, seatTypeId, ticketTypeId, activeAt` (tùy chọn; `activeAt` lọc `HieuLucTu <= activeAt < HieuLucDen`) | `[{MaQuyTac, DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, TenLoaiGhe, MaLoaiVe, TenLoaiVe}]` |
| 15 | `POST /api/price-rules` | **`INSERT INTO PRICE_RULE`** (trigger RB15 + CHECK + FK kiểm tra) | Body JSON theo mục 3.2 | HTTP 201 `{MaQuyTac}` |
| 16 | `PUT /api/price-rules/:id` | **`UPDATE PRICE_RULE`** (trigger RB15 + CHECK + FK kiểm tra) | Body JSON theo mục 3.2 | HTTP 200 `{MaQuyTac}`; không có mã → 404 |
| 17 | `DELETE /api/price-rules/:id` | `DELETE FROM PRICE_RULE` | — | HTTP 200 `{MaQuyTac}`; không có mã → 404 |
| 18 | `GET /api/price-rules/showtime-options` | `SELECT` mọi suất chiếu JOIN `MOVIE` | — | `[{MaSuatChieu, GioBatDau, DinhDangChieu, TrangThai, TenPhim}]` |
| 19 | `GET /api/price-rules/lookup` | **`SELECT fn_GiaVeApDung(?,?,?)`** | `showtimeId, seatTypeId, ticketTypeId` (bắt buộc) | `{Gia}`; lỗi của function (1644) → 400 |

*Ghi chú*: `SoGheDangGiu` là số ghế có `TrangThaiGhe = 'DANG_GIU'` và `ThoiDiemHetHanGiu > at` (ghế giữ quá hạn coi như đã nhả theo RB7).

### 3.1 Cấu trúc Body JSON cho POST / PUT Phim
```json
{
  "TenPhim": "Phim A",
  "ThoiLuong": 120,
  "NgayKhoiChieu": "2026-12-01",
  "NgonNgu": "Tiếng Việt",
  "NoiDungTomTat": null,
  "Trailer": null,
  "Poster": null,
  "GioiHanDoTuoi": "T13",
  "TrangThaiChieu": "SAP_CHIEU",
  "DaoDien": null,
  "DsTheLoai": [1, 3],
  "DsDienVien": ["Diễn viên A"]
}
```
- `DsTheLoai`, `DsDienVien` truyền vào SP dưới dạng chuỗi JSON `JSON.stringify(array)`. Chuỗi rỗng chuyển thành `null`.
- `ThoiLuong` nếu rỗng hoặc không phải số thì truyền `NULL` để SP tự bắt lỗi nghiệp vụ.

---

### 3.2 Cấu trúc Body JSON cho POST / PUT Quy tắc giá
```json
{
  "DinhDangChieu": "2D",
  "KhungGio": "TOI",
  "HieuLucTu": "2027-01-01 00:00:00",
  "HieuLucDen": "2028-01-01 00:00:00",
  "MucGia": 100000,
  "MaLoaiGhe": 1,
  "MaLoaiVe": 1
}
```
- Backend chỉ chặn dữ liệu sai kiểu (ngày giờ sai định dạng, mã không phải số nguyên dương). Khoảng hiệu lực, giá > 0, định dạng/khung giờ, FK và chồng lấn đều để CSDL kiểm tra, nên giao diện thấy đúng lỗi của trigger/CHECK.
- Khi trigger báo `RB15: ...` (1644), backend tìm thêm các quy tắc cùng 4 điều kiện có khoảng giao nhau và trả về `{ "message": "RB15: ...", "sqlCode": 1644, "conflicts": [ ...quy tắc... ] }` để giao diện chỉ rõ quy tắc xung đột.
- CHECK vi phạm (3819) và NOT NULL (1048) → 400; FK sai (1452) → 409.

---

## 4. Gợi ý cho Thủ tục Thống kê (Yêu cầu 2.3)

Thủ tục đã được cài đặt và kiểm tra tương thích trên MySQL 8:
📁 **`sql/08_procedure_occupancy_stats.sql`**

* **Thủ tục**: `sp_ThongKeLapDayGhe(p_Thang, p_Nam, p_MaPhim, p_TyLeToiThieu, p_ThoiDiemXet)`
* **Kỹ thuật CSDL**: Thực hiện `JOIN` qua 5 bảng (`SHOWTIME`, `MOVIE`, `SCREENING_ROOM`, `CINEMA`, `SHOWTIME_SEAT`), sử dụng hàm tổng hợp `COUNT`/`SUM`, mệnh đề `GROUP BY`, `HAVING` (lọc theo tỷ lệ tối thiểu), và `ORDER BY` theo tỷ lệ giảm dần.
* **Kết quả mẫu**:
  - Tháng 11/2026: trả về 8 suất chiếu.
  - Lọc `p_TyLeToiThieu = 10`: trả về 2 suất có tỷ lệ 12.50%.
  - Mốc `at = '2026-11-06 10:25:00'`: suất #6 ghi nhận đúng 2 ghế đang giữ còn hạn.

---

## 5. Gợi ý và Lưu ý Hoàn thiện SQL
- **Thủ tục tìm kiếm (`sp_SearchMovies`)**: Cần đảm bảo đã nạp vào database để API số 4 hoạt động thông suốt.
- **Hàm giá vé (`fn_GiaVeApDung`)**: Khi không tìm thấy quy tắc giá phù hợp, nên xuất thông báo lỗi bằng tiếng Việt có dấu đồng bộ với các thủ tục khác.
- **Các ca kiểm thử lỗi nghiệp vụ cần đáp ứng (Test Cases)**:
  - Sửa thời lượng của phim đang có suất chiếu mở bán ➔ Báo lỗi không cho phép thay đổi.
  - Xóa phim đã có suất chiếu ➔ Báo lỗi ràng buộc dữ liệu.
  - Thêm phim trùng tên và cùng ngày khởi chiếu ➔ Báo lỗi phim đã tồn tại.
- **Xung đột cổng CSDL**: Trên môi trường Windows, nếu chạy MySQL qua Docker thì cần lưu ý kiểm tra dịch vụ local `MySQL80` để tránh chiếm dụng cổng `3306`.

---

## 6. Hướng dẫn Kiểm tra Tích hợp Frontend & Backend
1. Tạo file `.env` trong thư mục `frontend` với nội dung `VITE_USE_MOCK=false`.
2. Khởi chạy Backend (`port 4000`) và Frontend (`npm run dev`).
3. Kiểm tra lần lượt các luồng:
   - Thêm, sửa, xóa phim tại màn hình Quản lý phim.
   - Chọn rạp và ngày tại màn hình Tìm kiếm suất chiếu, click vào giờ chiếu để mở bảng giá vé.
   - Lọc theo tháng và phim tại màn hình Thống kê tỷ lệ lấp đầy ghế.

---

## 7. Danh sách Task cần làm cho Backend (Checklist bàn giao)

Dưới đây là lộ trình các đầu việc cụ thể để bạn phụ trách Backend (Thông) dễ dàng theo dõi, kiểm thử và tùy biến theo tiến độ cá nhân:

### Giai đoạn 1: Chuẩn bị CSDL & Môi trường
- [ ] **Task 1.1 — Khởi động MySQL**:
  - Chạy `docker compose up -d` để khởi động container `cgv_mysql`.
  - Kiểm tra kết nối cổng `3306` (user: `root`, pass: `root`, database: `cgv_db`).
- [ ] **Task 1.2 — Nạp toàn bộ Procedures, Triggers, Functions**:
  - Toàn bộ 9 file SQL đã có sẵn trong thư mục `sql/` từ `01` đến `09`.
  - Cách nhanh nhất: ở thư mục gốc chạy `npm run db:reset` (tạo lại toàn bộ) hoặc `npm run db:reload` (chỉ nạp lại procedure/trigger/function, giữ dữ liệu).
  - Hoặc mở MySQL Workbench chạy lần lượt các file từ `sql/03_...` đến `sql/09_...`.
- [ ] **Task 1.3 — Kiểm tra danh mục đối tượng trong CSDL**:
  - Đảm bảo đã có đầy đủ: `sp_ThemPhim`, `sp_SuaPhim`, `sp_XoaPhim`, `sp_SearchMovies`, `sp_ThongKeLapDayGhe`, `fn_GiaVeApDung`, `fn_AvailablePoints`.

### Giai đoạn 2: Cài đặt và Chạy thử Backend
- [ ] **Task 2.1 — Cấu hình biến môi trường**:
  - Tại thư mục `backend/`, copy file `.env.example` thành file `.env`.
  - Đảm bảo các thông số kết nối đúng với CSDL máy bạn (`DB_PORT=3306`, `PORT=4000`).
- [ ] **Task 2.2 — Cài đặt thư viện & khởi chạy**:
  - Chạy `npm install` (nếu chưa cài node_modules).
  - Chạy `npm run dev` để khởi động server chế độ tự reload.
- [ ] **Task 2.3 — Test Health Check**:
  - Mở trình duyệt vào `http://localhost:4000/api/health`.
  - Kết quả mong đợi: `{ "status": "UP", "db": "cgv_db", "version": "8.0.x" }`.

### Giai đoạn 3: Kiểm thử các nhóm API chức năng
- [ ] **Task 3.1 — Kiểm thử Nhóm Phim (Màn hình 1 - Quản lý phim)**:
  - `GET /api/movies`: Trả về danh sách phim từ `sp_SearchMovies`.
  - `POST /api/movies`: Gọi `sp_ThemPhim`, trả về `{ MaPhim: ... }`.
  - `PUT /api/movies/:id`: Gọi `sp_SuaPhim`, cập nhật thông tin phim thành công.
  - `DELETE /api/movies/:id`: Gọi `sp_XoaPhim`.
  - *Kiểm tra bắt lỗi*: Nhập dữ liệu sai (vd thời lượng = -5, hoặc xóa phim đang có suất chiếu) ➔ Server phải trả về HTTP `400` kèm message tiếng Việt nguyên văn từ `SIGNAL 45000`.
- [ ] **Task 3.2 — Kiểm thử Nhóm Suất chiếu & Bảng giá vé (Màn hình 2)**:
  - `GET /api/showtimes?cinemaId=1&date=2026-11-07`: Trả về danh sách suất chiếu mở bán.
  - `GET /api/showtimes/4/detail`: Trả về chi tiết suất chiếu, đếm số ghế trống/giữ/bán, và mảng `BangGia` ma trận 3x3 tính từ `fn_GiaVeApDung`.
- [ ] **Task 3.3 — Hoàn thiện & Tùy biến Thủ tục Thống kê (Nhiệm vụ 2.3 của Thông)**:
  - `GET /api/statistics/occupancy?month=11&year=2026`: Gọi `sp_ThongKeLapDayGhe` trả về bảng danh sách suất kèm tỷ lệ lấp đầy.
  - *Tùy chỉnh*: File SQL gợi ý nằm tại `sql/08_procedure_occupancy_stats.sql`. Thông có thể giữ nguyên dùng luôn hoặc chỉnh sửa theo ý mình, backend đã map sẵn đầy đủ các tham số.

### Giai đoạn 4: Tích hợp với Frontend (E2E Integration)
- [ ] **Task 4.1 — Chuyển Frontend sang dùng Backend thật**:
  - Mở file `frontend/.env` (hoặc tạo mới), đặt:
    ```env
    VITE_USE_MOCK=false
    ```
- [ ] **Task 4.2 — Kiểm tra end-to-end trên giao diện**:
  - Mở terminal chạy backend: `cd backend && npm run dev`.
  - Mở terminal chạy frontend: `cd frontend && npm run dev` (mở trình duyệt `http://localhost:5173`).
  - Thử thêm một phim mới từ form ➔ kiểm tra xem dữ liệu có lưu thật vào MySQL không.
  - Thử click xem chi tiết suất chiếu, tra bảng giá vé và lọc thống kê lấp đầy ghế.
- [ ] **Task 4.3 — Bàn giao cho Triệu Phú chạy kiểm thử tổng hợp**:
  - Thông báo hoàn tất cho nhóm để Triệu Phú thực hiện Task 4 (Integrate & test đầu cuối theo phân công BTL2).

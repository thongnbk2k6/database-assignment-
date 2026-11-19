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

## 4. Gợi ý cho Thủ tục Thống kê (Yêu cầu 2.3)

File SQL gợi ý đã được chuẩn bị sẵn và kiểm tra tương thích trên MySQL 8:
📁 **`handoff/Goi Y SQL/ProcThongKeLapDayGhe.sql`**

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

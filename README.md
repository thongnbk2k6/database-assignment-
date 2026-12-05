# CGV Booking DB (MySQL 8)

Hệ thống cơ sở dữ liệu và ứng dụng quản trị rạp chiếu phim CGV (BTL môn Hệ Cơ Sở Dữ Liệu).  
Phần giá vé (2.2.1, 2.4): [cài đặt, kiểm thử và giải thích](docs/price_rule.md).

```
sql/01_schema.sql                  tạo database cgv_db + 27 bảng (PK, FK, UNIQUE, CHECK)
sql/02_seed.sql                    mock data
sql/03_procedures_movie.sql        procedure thêm/sửa/xóa phim (2.1)
sql/04_triggers_room_capacity.sql  trigger sức chứa phòng (2.2.2)
sql/05_triggers_price_rule.sql     trigger chống chồng lấn giá (2.2.1)
sql/06_function_ticket_price.sql   function lấy giá vé áp dụng (2.4)
sql/07_procedure_search_movies.sql procedure tìm kiếm phim & suất chiếu (2.3)
sql/08_procedure_occupancy_stats.sql procedure thống kê tỷ lệ lấp đầy ghế (2.3)
sql/09_function_available_points.sql function tính điểm khả dụng thành viên (2.4)
docker-compose.yml                 MySQL 8.0, tự chạy các file SQL trên khi khởi tạo volume mới
```

---

## 1. Hướng dẫn chạy Database

### Chạy bằng Docker (Khuyên dùng)
```bash
docker compose up -d          # lần đầu: tạo DB + nạp toàn bộ 9 file SQL (~30s)
docker compose down -v        # xóa sạch database và volume để nạp lại từ đầu
```
*Kết nối (MySQL Workbench / DBeaver / VS Code)*: `localhost:3306`, user `root`, pass `root`, database `cgv_db`.

### Không dùng Docker
Mở MySQL Workbench và chạy lần lượt các file trong thư mục `sql/` từ `01_schema.sql`, `02_seed.sql` đến `09_function_available_points.sql`.  
*Yêu cầu*: MySQL phiên bản **8.0.16+** (để ràng buộc `CHECK` có hiệu lực).

---

## 2. Hướng dẫn chạy Backend (Node.js + Express)

Backend lắng nghe tại cổng **`4000`**, cung cấp 11 REST API kết nối trực tiếp đến MySQL `cgv_db`.

```bash
cd backend
npm install
```

Tạo file `backend/.env` (sao chép từ `backend/.env.example`):
```env
PORT=4000
DB_HOST=localhost
DB_PORT=3306
DB_USER=root
DB_PASSWORD=root
DB_NAME=cgv_db
```

*(Tùy chọn)* Nạp nhanh toàn bộ 7 file Procedure/Trigger/Function vào MySQL container:
```powershell
powershell -File scripts/InstallProcedures.ps1
```

Khởi chạy server backend:
```bash
npm run dev
```
*Kiểm tra kết nối*: Mở `http://localhost:4000/api/health` ➔ Trả về `{ "status": "UP", "db": "cgv_db", "version": "8.0.x" }`.

---

## 3. Hướng dẫn chạy Frontend (React + Vite)

Frontend là ứng dụng **Cinema Admin** quản trị phim, tra cứu suất chiếu/giá vé và xem thống kê lấp đầy ghế.

```bash
cd frontend
npm install
npm run dev
```
Trình duyệt tự động mở tại `http://localhost:5173`.

### Chế độ dữ liệu của Frontend (`frontend/.env`):
- **Chế độ Mock (Mặc định)**: Không cần bật backend hay MySQL. Frontend tự giả lập dữ liệu và luật kiểm tra giống hệt SQL.
- **Chế độ gọi Backend thật**: Đặt biến môi trường trong `frontend/.env`:
  ```env
  VITE_USE_MOCK=false
  ```
  Vite sẽ tự động proxy các request `/api` sang `http://localhost:4000`.

---

## 4. Khác với lược đồ trong report

| Bảng | Thay đổi | Lý do |
|---|---|---|
| ADMIN | thêm `CapQuyen` | report 1.2.2 có nhắc |
| BOOKING | thêm `KenhBan`, `MaTKNhanVienLap` | feedback mục 6 |
| TICKET | thêm `MaTKNhanVienSoat` | report 1.2.2: lưu nhân viên soát vé |
| SHOWTIME_SEAT | FK `(MaSuatChieu, MaRap, SoPhong)` → SHOWTIME, `(MaDon, MaSuatChieu)` → BOOKING | RB4, feedback mục 1 |
| TICKET | FK `(MaDon, MaSuatChieu)` → BOOKING | RB4, feedback mục 2 |
| CINEMA, STAFF | FK `(MaTKQuanLy, MaRap)` và `(MaTKGiamSat, MaRap)` → STAFF | RB13 (cùng rạp) |
| PAYMENT | unique index: mỗi đơn tối đa 1 payment `THANH_CONG` | RB8 |

Các ràng buộc cần trigger/procedure (RB1, RB2, RB3, RB5–7, RB10, RB12, RB15 chồng lấn, chu trình giám sát, disjoint của USER_ACCOUNT) để cho phần 2.

---

## 5. Mock data tóm tắt

- Tài khoản 1–2 admin, 3–10 staff, 11–20 customer; mật khẩu mẫu `123456` (lưu SHA-256).
- 3 rạp, 5 phòng (có IMAX, 4DX), mỗi phòng 24 ghế (A,B thường · C VIP · D đôi).
- 8 phim, 9 suất: suất 1–3 đã chiếu, 4–8 mở bán, 9 bị hủy. "Hiện tại" của data = 2026-11-06.
- 11 đơn đủ các trường hợp: online/tại quầy, khách lẻ, dùng voucher, dùng điểm, thanh toán lỗi rồi thử lại, đang giữ ghế, hết hạn, bị hủy.
- Tiền thanh toán = vé + bắp nước − voucher − điểm×1000, đã kiểm tra khớp với PAYMENT.

---

## 6. Tài liệu Handoff & Đặc tả API
- Xem chi tiết danh sách 11 API endpoints, cấu trúc request/response JSON và checklist task bàn giao tại: [`handoff/BackendApiSpec.md`](handoff/BackendApiSpec.md).
- Gợi ý thủ tục thống kê lấp đầy ghế: [`handoff/Goi Y SQL/ProcThongKeLapDayGhe.sql`](handoff/Goi%20Y%20SQL/ProcThongKeLapDayGhe.sql).

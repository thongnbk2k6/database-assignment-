# Cinema Admin — Backend API (BTL2 Hệ CSDL)

Dự án Backend viết bằng **Node.js + Express + mysql2** phục vụ ứng dụng **Cinema Admin** (Mục 3: Hiện thực ứng dụng), kết nối trực tiếp đến cơ sở dữ liệu `cgv_db` trên MySQL 8.0.

---

## 1. Những gì đã được xây dựng sẵn

Khung backend đã được dựng hoàn chỉnh theo cấu trúc 3 lớp (3-layer architecture), liên kết đầy đủ với các Stored Procedure, Function và Trigger trong thư mục `sql/`:

```
backend/
├── src/
│   ├── Server.js               # Khởi tạo Express app, đăng ký routes, middleware CORS & xử lý lỗi tập trung
│   ├── Database.js             # Cấu hình Connection Pool mysql2/promise kết nối MySQL (charset utf8mb4)
│   ├── routes/
│   │   ├── LookupRoutes.js     # GET /api/genres, GET /api/cinemas
│   │   ├── MovieRoutes.js      # CRUD phim: GET /api/movies, POST, PUT, DELETE, GET /api/movies/:id, /options
│   │   ├── ShowtimeRoutes.js   # GET /api/showtimes, GET /api/showtimes/:id/detail (gọi fn_GiaVeApDung)
│   │   └── StatisticsRoutes.js # GET /api/statistics/occupancy (gọi sp_ThongKeLapDayGhe)
│   ├── repositories/
│   │   ├── LookupRepository.js     # Query danh mục thể loại, cụm rạp
│   │   ├── MovieRepository.js      # Gọi sp_SearchMovies, sp_ThemPhim, sp_SuaPhim, sp_XoaPhim
│   │   ├── ShowtimeRepository.js   # Query suất chiếu, đếm trạng thái ghế, tính ma trận giá qua fn_GiaVeApDung
│   │   └── StatisticsRepository.js # Gọi thủ tục sp_ThongKeLapDayGhe
│   └── utils/
│       ├── AsyncHandler.js     # Bọc async/await tránh crash ứng dụng khi có lỗi
│       └── SqlErrorMapper.js   # Bắt lỗi SQL nghiệp vụ (SIGNAL 45000 / code 1644) trả về HTTP 400 tiếng Việt
├── scripts/
│   └── InstallProcedures.ps1   # Script PowerShell nạp nhanh toàn bộ 7 file Procedure/Trigger/Function vào MySQL
├── .env.example                # File mẫu biến môi trường (PORT=4000, DB_HOST=localhost, DB_PORT=3306...)
└── package.json
```

### Điểm nổi bật đã xử lý sẵn cho Frontend:
1. **Xử lý lỗi nghiệp vụ (`SqlErrorMapper.js`)**: Khi MySQL ném lỗi từ Stored Procedure/Trigger bằng `SIGNAL SQLSTATE '45000'` (mã lỗi MySQL 1644), backend tự động ánh xạ thành HTTP `400` kèm JSON `{ "message": err.sqlMessage }`. Frontend sẽ đọc đúng thông báo lỗi này để tô đỏ trực tiếp vào ô nhập liệu tương ứng trên giao diện (Tên phim, Thời lượng, Thể loại, v.v.).
2. **Cấu hình `dateStrings: true`**: Giúp ngày tháng và giờ chiếu giữ nguyên định dạng chuỗi `YYYY-MM-DD` và `YYYY-MM-DD HH:mm:ss`, không bị lệch múi giờ UTC.
3. **Tương thích hoàn toàn với Vite Proxy**: Backend mặc định chạy cổng `4000`, Frontend đã cấu hình proxy ngầm mọi request `/api/...` về cổng này.

---

## 2. Hướng dẫn cài đặt & Khởi chạy

### Bước 1: Khởi động CSDL MySQL
Đảm bảo container MySQL đang chạy:
```bash
docker compose up -d
```
*(Nếu dùng MySQL cài trực tiếp trên máy, đảm bảo service MySQL đang chạy ở cổng 3306 và đã nạp `sql/01_schema.sql` cùng `sql/02_seed.sql`).*

### Bước 2: Nạp các Stored Procedures & Functions
Chạy script PowerShell để nạp toàn bộ thủ tục vào MySQL (chỉ cần chạy một lần nếu chưa nạp):
```powershell
cd backend
powershell -File scripts/InstallProcedures.ps1
```

### Bước 3: Cài đặt thư viện & Cấu hình môi trường
```bash
cd backend
npm install
```

Tạo file `.env` (copy từ `.env.example`):
```env
PORT=4000
DB_HOST=localhost
DB_PORT=3306
DB_USER=root
DB_PASSWORD=root
DB_NAME=cgv_db
```

### Bước 4: Chạy Backend
Chạy ở chế độ phát triển (tự reload khi sửa code):
```bash
npm run dev
```

Kiểm tra kết nối: mở trình duyệt hoặc gọi API:
`GET http://localhost:4000/api/health` ➔ Trả về `{ "status": "UP", "db": "cgv_db", "version": "8.0.x" }`.

---

## 3. Danh sách 11 API Endpoints đã map sẵn

| Endpoint | Method | Chức năng | Đối tượng SQL liên kết |
|---|---|---|---|
| `/api/health` | GET | Kiểm tra kết nối DB | Query `SELECT DATABASE()` |
| `/api/genres` | GET | Lấy danh sách thể loại | `SELECT FROM GENRE` |
| `/api/cinemas` | GET | Lấy danh sách cụm rạp | `SELECT FROM CINEMA` |
| `/api/movies/options` | GET | Danh sách phim rút gọn (cho dropdown) | `SELECT MaPhim, TenPhim FROM MOVIE` |
| `/api/movies` | GET | Tìm kiếm & lọc phim | `CALL sp_SearchMovies(?, ?, ?, ?)` |
| `/api/movies/:id` | GET | Lấy chi tiết 1 phim kèm thể loại, diễn viên | `SELECT FROM MOVIE, MOVIE_GENRE, MOVIE_ACTOR` |
| `/api/movies` | POST | Thêm phim mới | `CALL sp_ThemPhim(..., @ma)` |
| `/api/movies/:id` | PUT | Sửa thông tin phim | `CALL sp_SuaPhim(...)` |
| `/api/movies/:id` | DELETE | Xóa phim | `CALL sp_XoaPhim(...)` |
| `/api/showtimes` | GET | Lấy danh sách suất chiếu theo rạp và ngày | `SELECT FROM SHOWTIME JOIN CINEMA, ROOM` |
| `/api/showtimes/:id/detail` | GET | Chi tiết suất, đếm ghế và bảng giá vé | Query trạng thái ghế + `SELECT fn_GiaVeApDung()` |
| `/api/statistics/occupancy` | GET | Thống kê tỷ lệ lấp đầy ghế theo suất | `CALL sp_ThongKeLapDayGhe(?, ?, ?, ?, ?)` |

---

## 4. Ghi chú & Những việc Thông có thể tùy chỉnh thêm

1. **Thủ tục thống kê (2.3 của Thông)**:
   - Backend hiện tại đang gọi `sp_ThongKeLapDayGhe` trong `sql/08_procedure_occupancy_stats.sql`.
   - Nếu Thông muốn bổ sung/thay đổi logic tính toán, Thông có thể sửa trực tiếp trong file SQL đó hoặc sửa trong `StatisticsRepository.js`.
2. **Kiểm tra tích hợp với Frontend**:
   - Khi Backend đang chạy ở port 4000, mở thư mục `frontend/`, sửa file `.env` thành `VITE_USE_MOCK=false`.
   - Chạy `npm run dev` ở frontend và thử các thao tác: Thêm/Sửa/Xóa phim, Tra cứu suất chiếu và Xem bảng thống kê.
   - Khi cần quay lại chế độ demo độc lập không cần backend, chỉ cần xóa file `frontend/.env` hoặc đặt `VITE_USE_MOCK=true`.
3. **Chi tiết từng tham số request / response**: Tham khảo tài liệu đặc tả đầy đủ tại `handoff/BackendApiSpec.md`.

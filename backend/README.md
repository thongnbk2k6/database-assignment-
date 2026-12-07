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
│   │   ├── LookupRoutes.js     # GET /api/genres, /api/cinemas, /api/seat-types, /api/ticket-types
│   │   ├── MovieRoutes.js      # CRUD phim: GET /api/movies, POST, PUT, DELETE, GET /api/movies/:id, /options
│   │   ├── ShowtimeRoutes.js   # GET /api/showtimes, GET /api/showtimes/:id/detail (gọi fn_GiaVeApDung)
│   │   ├── StatisticsRoutes.js # GET /api/statistics/occupancy (gọi sp_ThongKeLapDayGhe)
│   │   └── PriceRuleRoutes.js  # CRUD /api/price-rules (trigger RB15), /lookup (gọi fn_GiaVeApDung)
│   ├── repositories/
│   │   ├── LookupRepository.js     # Query danh mục thể loại, cụm rạp, loại ghế, loại vé
│   │   ├── MovieRepository.js      # Gọi sp_SearchMovies, sp_ThemPhim, sp_SuaPhim, sp_XoaPhim
│   │   ├── ShowtimeRepository.js   # Query suất chiếu, đếm trạng thái ghế, tính ma trận giá qua fn_GiaVeApDung
│   │   ├── StatisticsRepository.js # Gọi thủ tục sp_ThongKeLapDayGhe
│   │   └── PriceRuleRepository.js  # INSERT/UPDATE/DELETE PRICE_RULE, tìm quy tắc xung đột, gọi fn_GiaVeApDung
│   └── utils/
│       ├── AsyncHandler.js     # Bọc async/await tránh crash ứng dụng khi có lỗi
│       └── SqlErrorMapper.js   # Bắt lỗi SQL nghiệp vụ (SIGNAL 45000 / code 1644) trả về HTTP 400 tiếng Việt
├── .env.example                # File mẫu biến môi trường (PORT=4000, DB_HOST=localhost, DB_PORT=3306...)
└── package.json
```

### Điểm nổi bật đã xử lý sẵn cho Frontend:
1. **Xử lý lỗi nghiệp vụ (`SqlErrorMapper.js`)**: Khi MySQL ném lỗi từ Stored Procedure/Trigger bằng `SIGNAL SQLSTATE '45000'` (mã lỗi MySQL 1644), backend tự động ánh xạ thành HTTP `400` kèm JSON `{ "message": err.sqlMessage }`. Frontend sẽ đọc đúng thông báo lỗi này để tô đỏ trực tiếp vào ô nhập liệu tương ứng trên giao diện (Tên phim, Thời lượng, Thể loại, v.v.).
2. **Cấu hình `dateStrings: true`**: Giúp ngày tháng và giờ chiếu giữ nguyên định dạng chuỗi `YYYY-MM-DD` và `YYYY-MM-DD HH:mm:ss`, không bị lệch múi giờ UTC.
3. **Tương thích hoàn toàn với Vite Proxy**: Backend mặc định chạy cổng `4000`, Frontend đã cấu hình proxy ngầm mọi request `/api/...` về cổng này.

---

## 2. Hướng dẫn cài đặt & Khởi chạy

**Cách nhanh nhất** là chạy từ thư mục gốc của repo (xem [README gốc](../README.md#1-cài-đặt-và-chạy-nhanh)):
```bash
npm run setup   # cài thư viện, tạo backend/.env, nạp database
npm run dev     # chạy backend + frontend
```

### Chạy riêng backend
1. Bật MySQL: `npm run db:up` (Docker) hoặc bật service MySQL trên máy (Windows: `MySQL80`), cổng 3306.
2. Tạo file `backend/.env` (copy từ `.env.example`), sửa `DB_PASSWORD` nếu MySQL của bạn dùng mật khẩu khác:
   ```env
   PORT=4000
   DB_HOST=localhost
   DB_PORT=3306
   DB_USER=root
   DB_PASSWORD=root
   DB_NAME=cgv_db
   ```
3. Nạp database từ thư mục gốc: `npm run db:reset`. Sau khi sửa procedure/trigger/function trong `sql/`, dùng `npm run db:reload` để nạp lại mà không mất dữ liệu.
4. Cài thư viện và chạy ở chế độ phát triển (tự reload khi sửa code):
   ```bash
   cd backend
   npm install
   npm run dev
   ```

Kiểm tra kết nối: mở trình duyệt hoặc gọi API:
`GET http://localhost:4000/api/health` ➔ Trả về `{ "status": "UP", "db": "cgv_db", "version": "8.0.x" }`.

---

## 3. Danh sách 19 API Endpoints đã map sẵn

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
| `/api/seat-types` | GET | Danh sách loại ghế | `SELECT FROM SEAT_TYPE` |
| `/api/ticket-types` | GET | Danh sách loại vé | `SELECT FROM TICKET_TYPE` |
| `/api/price-rules` | GET | Danh sách / lọc quy tắc giá | `SELECT FROM PRICE_RULE JOIN SEAT_TYPE, TICKET_TYPE` |
| `/api/price-rules` | POST | Thêm quy tắc giá | `INSERT INTO PRICE_RULE` (trigger RB15 kiểm tra chồng lấn) |
| `/api/price-rules/:id` | PUT | Sửa quy tắc giá | `UPDATE PRICE_RULE` (trigger RB15 kiểm tra chồng lấn) |
| `/api/price-rules/:id` | DELETE | Xóa quy tắc giá | `DELETE FROM PRICE_RULE` |
| `/api/price-rules/showtime-options` | GET | Danh sách suất chiếu để tra giá | `SELECT FROM SHOWTIME JOIN MOVIE` |
| `/api/price-rules/lookup` | GET | Tra giá áp dụng cho suất + loại ghế + loại vé | `SELECT fn_GiaVeApDung(?, ?, ?)` |

---

## 4. Ghi chú & Những việc Thông có thể tùy chỉnh thêm

1. **Thủ tục thống kê (2.3 của Thông)**:
   - Backend hiện tại đang gọi `sp_ThongKeLapDayGhe` trong `sql/08_procedure_occupancy_stats.sql`.
   - Nếu Thông muốn bổ sung/thay đổi logic tính toán, Thông có thể sửa trực tiếp trong file SQL đó hoặc sửa trong `StatisticsRepository.js`.
2. **Kiểm tra tích hợp với Frontend**:
   - Chạy `npm run dev` ở thư mục gốc (frontend tự gọi backend thật) và thử các thao tác: Thêm/Sửa/Xóa phim, Tra cứu suất chiếu và Xem bảng thống kê.
   - Khi cần chế độ demo độc lập không cần backend, chạy `npm run dev:mock`.
3. **Chi tiết từng tham số request / response**: Tham khảo tài liệu đặc tả đầy đủ tại `docs/BackendApiSpec.md`.

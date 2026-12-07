# CGV Booking DB (MySQL 8)

Hệ thống cơ sở dữ liệu và ứng dụng quản trị rạp chiếu phim CGV (BTL môn Hệ Cơ Sở Dữ Liệu).  
Phần giá vé (2.2.1, 2.4): [cài đặt, kiểm thử và giải thích](docs/price_rule.md).

```
sql/01_schema.sql                  tạo database cgv_db + 27 bảng (PK, FK, UNIQUE, CHECK)
sql/02_seed.sql                    dữ liệu mẫu
sql/03_procedures_movie.sql        procedure thêm/sửa/xóa phim (2.1)
sql/04_triggers_room_capacity.sql  trigger sức chứa phòng (2.2.2)
sql/05_triggers_price_rule.sql     trigger chống chồng lấn giá (2.2.1)
sql/06_function_ticket_price.sql   function lấy giá vé áp dụng (2.4)
sql/07_procedure_search_movies.sql procedure tìm kiếm phim & suất chiếu (2.3)
sql/08_procedure_occupancy_stats.sql procedure thống kê tỷ lệ lấp đầy ghế (2.3)
sql/09_function_available_points.sql function tính điểm khả dụng thành viên (2.4)
backend/                           REST API (Node.js + Express + mysql2), cổng 4000
frontend/                          Cinema Admin (React + Vite + antd), cổng 5173
scripts/                           script cài đặt, nạp database (chạy qua npm ở thư mục gốc)
tests/                             kiểm thử SQL
docs/                              tài liệu (giá vé, đặc tả API)
docker-compose.yml                 MySQL 8.0, tự chạy các file SQL trên khi khởi tạo volume mới
```

---

## 1. Cài đặt và chạy nhanh

Yêu cầu: **Node.js 20+** và **MySQL 8.0.16+**. MySQL có thể cài trên máy hoặc chạy bằng Docker. **Lần đầu, chuẩn bị MySQL theo hệ điều hành của bạn ở [mục 2](#2-chuẩn-bị-theo-hệ-điều-hành)**.

Mọi lệnh dưới đây chạy ở **thư mục gốc** của repo, không cần `cd` vào `backend/` hay `frontend/`. Lệnh giống nhau trên Windows (PowerShell/CMD), Linux, macOS và WSL.

```bash
npm run setup   # cài thư viện cho gốc + backend + frontend, tạo backend/.env, nạp database
npm run dev     # chạy backend (http://localhost:4000) và frontend (http://localhost:5173) cùng lúc
```

`npm run setup` sẽ:
1. Chạy `npm install` ở gốc. Bước `postinstall` tự cài tiếp `backend/` và `frontend/`.
2. Tạo `backend/.env` từ `backend/.env.example` nếu chưa có (mặc định user `root`, pass `root`, khớp với Docker). **Nếu dùng MySQL cài trên máy với mật khẩu khác thì sửa `DB_PASSWORD` trong file này**, rồi chạy `npm run db:reset`.
3. Nếu MySQL chưa chạy mà máy có Docker thì tự `docker compose up -d`.
4. Tạo lại database `cgv_db` từ toàn bộ `sql/*.sql`.

`npm run dev` kiểm tra MySQL trước, sau đó chạy backend và frontend trong cùng một terminal (log có tiền tố `[be]`, `[fe]`). Bấm `Ctrl+C` để tắt cả hai. Frontend ở chế độ này gọi backend thật qua proxy `/api` (cấu hình trong `frontend/.env.live`).

### Các lệnh khác

| Lệnh | Tác dụng |
|---|---|
| `npm run dev:mock` | Chỉ chạy frontend với dữ liệu giả (`frontend/src/mock`), không cần MySQL hay backend |
| `npm run db:reset` | Xóa và tạo lại `cgv_db` từ `sql/01` → `sql/09` (mất dữ liệu đã thêm tay) |
| `npm run db:reload` | Chỉ nạp lại procedure/trigger/function (`sql/03` trở đi), **giữ nguyên dữ liệu**. Dùng sau khi sửa một file SQL |
| `npm run db:check` | Kiểm tra kết nối MySQL và đã có `cgv_db` chưa |
| `npm run db:up` | Bật MySQL bằng Docker (`docker compose up -d`) |
| `docker compose down -v` | Tắt container và xóa sạch dữ liệu Docker; lần `db:up` sau sẽ nạp lại từ đầu |

Các lệnh `db:*` nạp SQL bằng thư viện `mysql2` của backend nên chạy được với cả MySQL cài trên máy lẫn Docker, không cần `mysql` CLI. Thông số kết nối lấy từ `backend/.env`. Nếu không muốn dùng script, có thể mở MySQL Workbench và chạy lần lượt các file `sql/01_schema.sql` → `sql/09_function_available_points.sql`.

*Kết nối bằng MySQL Workbench / DBeaver / VS Code*: `localhost:3306`, database `cgv_db`, user và mật khẩu như trong `backend/.env`.

---

## 2. Chuẩn bị theo hệ điều hành

Chọn **một** cách chạy MySQL: Docker **hoặc** MySQL cài trên máy. Cả hai cùng dùng cổng `3306`, nên không bật cùng lúc.

### Windows

Chạy các lệnh `npm` trong **PowerShell** hoặc **CMD**.

**Cách A: MySQL cài trên máy (service `MySQL80`)**
```powershell
Get-Service MySQL80                              # Status phải là Running
Start-Service MySQL80                            # nếu đang Stopped (PowerShell quyền Administrator)
Copy-Item backend\.env.example backend\.env      # rồi sửa DB_PASSWORD = mật khẩu root của MySQL80
npm run setup
```

**Cách B: Docker Desktop**
1. Cài và mở [Docker Desktop](https://www.docker.com/products/docker-desktop/).
2. Nếu máy có service `MySQL80` thì tắt để nhường cổng 3306 (PowerShell quyền Administrator):
   ```powershell
   Stop-Service MySQL80
   Set-Service MySQL80 -StartupType Manual   # không tự bật lại khi khởi động máy
   ```
3. Chạy `npm run setup`. Script tự bật container nếu MySQL chưa chạy.

### Linux (Ubuntu/Debian)

1. **Node.js 20+**: cài qua [nvm](https://github.com/nvm-sh/nvm) hoặc [NodeSource](https://github.com/nodesource/distributions). Bản `nodejs` trong repo Ubuntu thường quá cũ.
2. **Chọn một trong hai cách cài MySQL:**
   - **Docker (khuyên dùng):** cài Docker Engine theo [hướng dẫn chính thức](https://docs.docker.com/engine/install/ubuntu/). Cách này có sẵn `docker compose`. Nếu cài `docker.io` từ repo Ubuntu thì cài thêm `docker-compose-v2`. Sau đó cho phép chạy Docker không cần `sudo`:
     ```bash
     sudo systemctl enable --now docker
     sudo usermod -aG docker $USER
     newgrp docker        # hoặc đăng xuất rồi đăng nhập lại
     docker ps            # không còn báo "permission denied"
     ```
   - **MySQL cài trên máy:** chạy `sudo apt install mysql-server`. Trên Ubuntu, `root` mặc định đăng nhập bằng `auth_socket` nên backend không vào được bằng mật khẩu. Đặt mật khẩu cho `root` (khớp với `backend/.env`):
     ```bash
     sudo mysql -e "ALTER USER 'root'@'localhost' IDENTIFIED WITH caching_sha2_password BY 'root';"
     ```
3. Chạy `npm run setup`.

**macOS** làm tương tự Linux: dùng Docker Desktop, hoặc chạy `brew install mysql && brew services start mysql` rồi đặt mật khẩu `root` khớp với `backend/.env`.

### WSL (Windows Subsystem for Linux)

Làm theo phần **Linux** ở trên, chạy bên trong WSL. Nếu đã cài Docker Desktop trên Windows thì không cần cài Docker trong WSL: bật **Docker Desktop → Settings → Resources → WSL Integration** cho distro của bạn. Ngoài ra cần lưu ý:

- **Chạy mọi thứ trong WSL** (cả `npm` lẫn `docker`), không chạy lẫn với PowerShell. `node_modules` cài trên hệ điều hành nào chỉ chạy được trên hệ điều hành đó (xem lỗi `esbuild` ở bảng dưới).
- **`localhost` trong WSL không phải Windows**: backend chạy trong WSL không kết nối được service `MySQL80` trên Windows. Hãy dùng MySQL bằng Docker trong WSL.
- **Trình duyệt trên Windows** vẫn mở `http://localhost:5173` bình thường, vì WSL2 tự chuyển cổng sang Windows.
- **Nên clone repo vào thư mục home của WSL** (`~/...`) thay vì `/mnt/c` hay `/mnt/d`. Truy cập ổ Windows từ WSL chậm, và tự reload khi sửa file (Vite, `node --watch`) có thể không hoạt động.

### Lỗi thường gặp

| Thông báo | Nguyên nhân | Cách sửa |
|---|---|---|
| `Không kết nối được MySQL tại localhost:3306` | MySQL chưa chạy. Trên WSL: đang trỏ tới MySQL của Windows | Bật MySQL (`npm run db:up` hoặc service MySQL). Trên WSL dùng Docker |
| `MySQL từ chối user "root"` | `DB_PASSWORD` trong `backend/.env` sai. Trên Ubuntu: `root` đang dùng `auth_socket` | Sửa `backend/.env`, hoặc đặt mật khẩu như ở phần Linux, rồi `npm run db:reset` |
| `permission denied ... /var/run/docker.sock` | User chưa thuộc nhóm `docker` | `sudo usermod -aG docker $USER`, rồi đăng nhập lại (WSL: `wsl --shutdown` trong PowerShell) |
| `docker: 'compose' is not a docker command` | Thiếu plugin Docker Compose v2 | `sudo apt install docker-compose-v2` (hoặc `docker-compose-plugin` từ repo Docker) |
| `port is already allocated` / `address already in use` (3306) | Một MySQL khác đang giữ cổng 3306 | Tắt MySQL đó (Windows: `Stop-Service MySQL80`, Linux: `sudo systemctl stop mysql`) |
| `You installed esbuild for another platform` | `node_modules` được cài từ hệ điều hành khác (Windows ↔ WSL/Linux) | Xóa `node_modules`, `backend/node_modules`, `frontend/node_modules` rồi `npm run setup` |

---

## 3. Backend và Frontend

- **Backend** (`backend/`, Node.js + Express): cổng **`4000`**, cung cấp 19 REST API kết nối trực tiếp đến `cgv_db`. Kiểm tra: mở `http://localhost:4000/api/health`, kết quả mong đợi là `{ "status": "UP", "db": "cgv_db", "version": "8.0.x" }`. Chi tiết xem [backend/README.md](backend/README.md).
- **Frontend** (`frontend/`, React + Vite): ứng dụng **Cinema Admin** quản trị phim, quản lý quy tắc giá vé (`PRICE_RULE`, trigger RB15, tra giá bằng `fn_GiaVeApDung`), tra cứu suất chiếu/giá vé và xem thống kê lấp đầy ghế, tại `http://localhost:5173`.
  - `npm run dev` (gốc): gọi backend thật. Vite proxy các request `/api` sang `http://localhost:4000`.
  - `npm run dev:mock` (gốc): dùng dữ liệu giả, frontend tự giả lập luật kiểm tra giống SQL.

Vẫn có thể chạy riêng từng phần như trước: `cd backend && npm run dev` hoặc `cd frontend && npm run dev`. Chạy frontend riêng thì mặc định dùng mock, muốn gọi backend thì đặt `VITE_USE_MOCK=false` trong `frontend/.env`.

---

## 4. Khác với lược đồ BTL1

| Bảng | Thay đổi | Lý do |
|---|---|---|
| ADMIN | thêm `CapQuyen` | BTL1 mục 1.2.2: quản trị viên có cấp quyền |
| BOOKING | thêm `KenhBan`, `MaTKNhanVienLap` | BTL1 mục 1.2.2: đơn tại quầy ghi nhân viên lập |
| TICKET | thêm `MaTKNhanVienSoat` | BTL1 mục 1.2.2: lưu nhân viên soát vé |
| SHOWTIME_SEAT | FK `(MaSuatChieu, MaRap, SoPhong)` → SHOWTIME, `(MaDon, MaSuatChieu)` → BOOKING | RB4 |
| TICKET | FK `(MaDon, MaSuatChieu)` → BOOKING | RB4 |
| CINEMA, STAFF | FK `(MaTKQuanLy, MaRap)` và `(MaTKGiamSat, MaRap)` → STAFF | RB13 (cùng rạp) |
| PAYMENT | unique index: mỗi đơn tối đa 1 payment `THANH_CONG` | RB8 |

RB15 (chống chồng lấn quy tắc giá) được hiện thực bằng trigger trong `sql/05_triggers_price_rule.sql`. Các ràng buộc cần trigger hoặc thủ tục ghi dữ liệu khác (RB1, RB2, RB3, RB5–7, RB10, RB12, chu trình giám sát, đặc biệt hóa rời nhau của USER_ACCOUNT) chưa được hiện thực; dữ liệu mẫu được soạn để thỏa các ràng buộc này.

---

## 5. Dữ liệu mẫu tóm tắt

- Tài khoản 1–2 và 21–23 admin, 3–10 và 24–25 staff, 11–20 customer; mật khẩu mẫu `123456` (lưu SHA-256).
- 5 rạp, 7 phòng (có IMAX, 4DX; rạp 4 và 5 mỗi rạp một phòng thường, chưa có suất chiếu), mỗi phòng 24 ghế (A,B thường · C VIP · D đôi).
- 8 phim, 9 suất: suất 1–3 đã chiếu, 4–8 mở bán, 9 bị hủy. "Hiện tại" của data = 2026-11-06.
- 14 đơn đủ các trường hợp: online/tại quầy, khách lẻ, dùng voucher, dùng điểm, thanh toán lỗi rồi thử lại, đang giữ ghế, hết hạn, bị hủy.
- Tiền thanh toán = vé + bắp nước − voucher − điểm×1000, đã kiểm tra khớp với PAYMENT.

---

## 6. Đặc tả API
- Danh sách 19 API endpoint và cấu trúc request/response JSON: [`docs/BackendApiSpec.md`](docs/BackendApiSpec.md).
- Thủ tục thống kê lấp đầy ghế: [`sql/08_procedure_occupancy_stats.sql`](sql/08_procedure_occupancy_stats.sql).

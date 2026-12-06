# Rà soát báo cáo BTL2 – `BTL2_CGV_Report.docx`

Tài liệu này dành cho nhóm L04_N1, dùng trước khi nộp báo cáo. Nó ghi lại:

- báo cáo đã đáp ứng yêu cầu nào;
- kết quả nào đã được chạy thật và bằng chứng nằm ở đâu;
- những thông tin nhóm còn phải bổ sung.

Báo cáo mô tả mã nguồn tại commit `1f282d7`, cộng với các thay đổi chưa commit trong `sql/05_triggers_price_rule.sql`, `sql/08_procedure_occupancy_stats.sql` và `tests/price_rule.sql`.

- Ngày 06/12/2026, theo yêu cầu của nhóm, `sql/02_seed.sql` được bổ sung dữ liệu để mọi bảng có ít nhất 5 dòng (mục 2.2).
- Ngoài tệp đó, không tệp nào trong `sql/`, `backend/`, `frontend/` hay `tests/` bị sửa, kể cả `backend/.env`.

## 1. Đối chiếu yêu cầu của spec

| Yêu cầu (Mô tả BTL2) | Trạng thái | Mục báo cáo | Ghi chú |
|---|---|---|---|
| 1.1 Tạo bảng, PK, FK, ràng buộc | Đạt một phần | 2.1, 2.2 | Đủ 27 bảng, 40 FK, 43 CHECK. RB1, RB2, RB3, RB6, RB7, RB10 chưa hiện thực (Bảng 2.4). |
| 1.2 Dữ liệu mẫu ≥ 5 dòng mỗi bảng | Đạt | 2.3 | 27/27 bảng có ít nhất 5 dòng, khớp `SELECT COUNT(*)`; 13 ca DATA đều PASS. |
| 2.1 Thủ tục thêm, sửa, xóa | Đạt | 3.1 | Nhóm PROCEDURE trong `test_cgv.sql`: 82/82 PASS. |
| 2.2.1 Trigger ràng buộc nghiệp vụ (RB15) | Đạt, có hạn chế | 3.2 | Không giữ được RB15 ở READ COMMITTED khi hai phiên chạy đồng thời (1 ca FAIL). |
| 2.2.2 Trigger thuộc tính dẫn xuất (`SucChua`) | Đạt | 3.2 | 31/31 PASS. |
| 2.3 Hai thủ tục truy vấn | Đạt | 3.3 | Bảng 3.7 và 3.8 là kết quả chạy thật. |
| 2.4 Hai hàm | Đạt | 3.4 | Bảng 3.10 và 3.11 là kết quả chạy thật. `fn_AvailablePoints` không có giao diện. |
| 3.1 Giao diện thêm, sửa, xóa | Đạt | 4.2 | Hình 4.2 và 4.3. |
| 3.2 Danh sách từ thủ tục 2.3 | Đạt | 4.2 | Hình 4.2. |
| 3.3 Giao diện cho thủ tục hoặc hàm khác | Đạt | 4.2 | Hình 4.4–4.6. |
| Mỗi thành viên viết ít nhất một câu lệnh ở phần 2 | **Cần nhóm xác nhận** | Bảng phân công | Bảng được suy ra từ lịch sử git. |
| Bố cục theo đề cương | Đạt | Toàn bộ | Đề mục đánh số đến cấp 2. Tên từng đối tượng là Heading 3, không đánh số. |

## 2. Kết quả đã chạy thật (06/12/2026, sau khi bổ sung dữ liệu mẫu)

Môi trường kiểm thử:

- Máy chủ MySQL 8.0.46 tạm thời, tách biệt với dịch vụ MySQL80 trên máy.
- Lắng nghe trên 127.0.0.1:3407, múi giờ `+07:00`, mức cô lập mặc định REPEATABLE READ.
- Dữ liệu là một CSDL mới, nạp `sql/01`–`09`.
- Dữ liệu và tài khoản đang có trên dịch vụ MySQL80 không bị đụng tới.

Bằng chứng lưu trong `docs/report/evidence/`:

| Tệp | Nội dung | Kết quả |
|---|---|---|
| `row_counts.tsv` | `SELECT COUNT(*)` từng bảng | Khớp Bảng 2.5. |
| `test_cgv_result.txt` | Đầu ra `mysql < tests/test_cgv.sql` | 460 ca: 460 PASS, 0 FAIL (chạy lại sau khi bỏ kiểm tra khoảng rỗng khỏi trigger RB15). |
| `price_rule_rerun.json` | Chạy lại `tests/run_price_rule.py` | 114 ca: 113 PASS, 1 FAIL (ca RACE UPDATE READ COMMITTED). Cùng nội dung được ghi đè vào `tests/results/price_rule_mysql8.json`. |
| `demo_statements.json` | Các câu lệnh minh họa trong chương 3 và Phụ lục B | Số liệu trong Bảng 3.3, 3.7, 3.8, 3.10, 3.11 và đoạn minh họa `SucChua` được lấy từ tệp này. So với lần chạy 05/12, chỉ Bảng 3.8 (thống kê lấp đầy) và điểm của khách 16, 17, 18 thay đổi. |
| `delta_seed_2026-12-06.sql`, `delta_seed_rooms_2026-12-06.sql` | Chỉ các dòng mới của `02_seed.sql`, mỗi tệp chạy trong một giao dịch, theo thứ tự này | Dùng để cập nhật CSDL đã nạp bản seed cũ mà không xóa dữ liệu. |
| `run_demos.py` | Script sinh `demo_statements.json` | Đọc mật khẩu từ biến môi trường `CGV_TEST_DB_PASSWORD`; mặc định là rỗng. |
| `take_screenshots.mjs`, `take_screenshots_part2.mjs` | Script puppeteer chụp Hình 4.2–4.6 | Xem mục 2.1. |

Trước đây `test_cgv.sql` có 4 ca FAIL (C94, C95, R21, R22) vì một thay đổi chưa commit ngày 21/11/2026 thêm vào trigger RB15 đoạn `IF NEW.HieuLucTu >= NEW.HieuLucDen` phát lỗi 1644 trước CHECK 3819. Ngày 06/12/2026 nhóm quyết định bỏ đoạn này vì nó lặp lại `chk_price_hieuluc` và trái với lưu ý của spec. Các thay đổi:

- `sql/05_triggers_price_rule.sql` trở lại đúng bản đã commit (`19ab03a`);
- `tests/price_rule.sql`: T22, T23, T26, T27, T50–T53 kỳ vọng lỗi 3819 `chk_price_hieuluc`;
- `docs/price_rule.md`, `docs/price_rule_test_review.md`, mục 3.2 và chương 5 của báo cáo cập nhật theo;
- trigger trong container Docker `cgv_mysql` được nạp lại bằng tệp 05 (chỉ DROP/CREATE trigger, không đụng dữ liệu).

### 2.1 Dữ liệu bổ sung và nạp vào Docker

Dữ liệu mới gồm:

- 2 hạng thành viên (`PLATINUM`, `DIAMOND`) và 7 dòng `TIER_VOUCHER`;
- 3 quản trị viên (một tài khoản bị khóa) và 2 rạp mới, mỗi rạp có quản lý và một phòng thường 24 ghế, chưa có suất chiếu;
- 2 loại ghế, 2 loại vé, 4 quy tắc giá cho loại vé mới;
- voucher `THANHVIENMOI` cho hạng MEMBER;
- 3 đơn đã thanh toán (12–14) kèm vé, thanh toán, sản phẩm, voucher và điểm tích lũy khớp số tiền;
- 2 đánh giá thỏa RB12.

Ca D02 của `tests/test_cgv.sql` trước đây kỳ vọng đúng 5 phòng có 24 ghế. Nó đã được sửa thành “không phòng nào có `SucChua` khác 24”: giữ ý định cũ, không phụ thuộc số phòng. Các mã, ghế và suất mới được chọn để không trùng dữ liệu mà hai bộ kiểm thử dùng.

Nạp vào container `cgv_mysql` trong WSL:

- Trước khi nạp, CSDL trong container trùng hoàn toàn với bản seed cũ.
- Đã chạy lần lượt `delta_seed_2026-12-06.sql` và `delta_seed_rooms_2026-12-06.sql`. Bản dump dữ liệu của container trùng với bản dump của CSDL nạp mới từ `sql/01`–`09`.
- Bản đầu của script phòng dùng `INSERT INTO SEAT ... SELECT ... FROM SCREENING_ROOM` như tệp 02. Câu này bị lỗi 1442 vì trigger `SucChua` cập nhật đúng bảng đang được đọc; giao dịch đã được hủy. Bản cuối lấy danh sách phòng từ hằng. Báo cáo ghi hạn chế này ở mục 5.2.
- Container vẫn đang chạy.

### 2.2 Ảnh giao diện

Cách chạy:

- Backend chạy từ `backend/` trên cổng 4100. Thông tin kết nối truyền qua biến môi trường; `dotenv` không ghi đè biến đã có, nên `backend/.env` giữ nguyên.
- Frontend chạy ở chế độ `--mode live` (`VITE_USE_MOCK=false`) trên cổng 5273, proxy `/api` sang cổng 4100.
  - Frontend được chạy từ một bản sao trong thư mục tạm, cài bằng `npm ci`.
  - Lý do: `frontend/node_modules` trong repo thiếu `@rollup/rollup-win32-x64-msvc`, có lẽ vì được cài từ WSL.
  - Mã nguồn của bản sao giống hệt repo.
- Cổng 4000 và 5173 trên máy đang bị `wslrelay` chiếm nên không dùng. Tiến trình đó không bị dừng.

Script chụp ghi lại các lời gọi `/api/...` và mã trả về. Không ảnh nào lấy từ dữ liệu mock.

Hình 4.3 (`ui_movies_duplicate_error_modal.png`) được cắt từ ảnh toàn màn hình để chỉ còn hộp thoại; nội dung không bị sửa.

## 3. Hạn chế còn lại (đã ghi trong báo cáo)

1. Trigger RB15 không giữ được ràng buộc ở READ COMMITTED khi hai phiên ghi đồng thời: ca RACE, TC06.
2. Race condition của `sp_ThemPhim` vẫn **chưa được kiểm thử**.
   - Kiểm tra trùng tên và ngày khởi chiếu chạy trước `START TRANSACTION`.
   - Bảng `MOVIE` không có `UNIQUE(TenPhim, NgayKhoiChieu)`.
   - Vì vậy hai phiên cùng gọi có thể cùng thành công.
3. Kết quả của `fn_AvailablePoints` và của `sp_ThongKeLapDayGhe` khi không truyền mốc phụ thuộc `NOW()`, nên sẽ đổi theo ngày chạy.
4. Backend và frontend không có bộ kiểm thử tự động. Hai `package.json` không có script `test`. Các chức năng chỉ được kiểm tra thủ công qua giao diện.

## 4. Thông tin nhóm cần bổ sung trước khi nộp

1. **Bảng phân công.** Cần làm rõ:
   - tài khoản git `phudayyy` là của ai (báo cáo đang ghi cho Nguyễn Triệu Phú);
   - ai viết `08_procedure_occupancy_stats.sql`: tệp do Hà Ngọc Khải commit, nhưng `backend/README.md` ghi là phần của Thông. Báo cáo đang ghi cho Thông, và Bảng 5.3 ghi “mỗi thành viên phụ trách ít nhất một đối tượng” dựa trên điều này;
   - thủ tục `sp_ThongKeSoGheDaBanTheoPhim` trên nhánh `booking_and_payment` có cần hợp nhất vào `main` hay không.
2. **Chỉnh sửa trực tiếp trong Word.** Hai lượt nhóm sửa tay ngày 06/12/2026 (19:05 và 20:17) đã được đưa vào `generate_report.py`, kể cả ô của Thông, câu dẫn Bảng 3.5, đoạn “ba trường hợp biên” của `SucChua`, đoạn thứ hai của Kết luận và tài liệu tham khảo [1], [2]. Bản sửa tay được lưu ở thư mục tạm trước khi ghi đè. Nên sửa nội dung trong script, vì chạy lại script sẽ ghi đè các chỉnh sửa trong Word.
3. **Ngày trên trang bìa.** Trang bìa đang ghi “HO CHI MINH CITY, DECEMBER 2026”. BTL1 ghi tháng 10/2026, còn spec ghi các mốc nộp năm 2025. Nhóm cần chọn ngày đúng.
4. **Nhãn lớp/nhóm “L04_N1”.** Nhãn này lấy từ tên tệp BTL1, cần xác nhận.

## 5. Các lượt rà soát đã thực hiện

- **Rà soát như người chấm (06/12/2026).** Đã sửa:
  - bỏ “Cần nhóm xác nhận” ở Bảng 5.3; mục 1.1 ghi “Đáp ứng” (ràng buộc cần trigger hoặc thủ tục thuộc phần 2, xem Bảng 2.4);
  - bỏ các câu lộ việc sinh báo cáo bằng script (“sinh tự động”, “khi sinh báo cáo”), câu phòng thủ về dữ liệu mock, câu tự trích README, “không thêm dòng giả”;
  - thay “spec” bằng “đề bài”; Việt hóa client, notification, tooltip, routine;
  - tách các bước của `fn_GiaVeApDung` thành danh sách; viết lại các câu văn GenAI (“quyết định có chủ ý”);
  - thêm trích dẫn [1]–[8] vào thân bài; thêm hướng phát triển ở Kết luận;
  - sửa lỗi bảng phân công (“repositoty”, “mockdata”, dấu câu, ô bằng chứng của Thông);
  - sửa comment nội bộ trong `sql/03`, `04`, `05`, `06` (chỉ comment, không đổi logic; chạy lại 460/460 và 113/114);
  - cập nhật `README.md`: số rạp, phòng, đơn, tài khoản của dữ liệu mẫu; bỏ “feedback mục…”, “Handoff”, “bàn giao”.

- **Kỹ thuật.** Đối chiếu từng khẳng định với mã nguồn, sau đó với kết quả chạy thật.
  - Bảng phân nhóm CHECK sửa thành 16 miền liệt kê, 16 miền số và 11 liên thuộc tính.
  - Mô tả các lịch đồng thời sửa thành 5 lịch PASS: 3 lịch ở REPEATABLE READ và 2 lịch INSERT ở READ COMMITTED.
  - Vị trí `START TRANSACTION` trong `sp_ThemPhim` được mô tả lại cho đúng.
  - Câu minh họa xóa ghế cũ sẽ bị `fk_ss_seat` chặn, nên đã thay bằng ví dụ thêm rồi xóa ghế hàng E.
  - Mọi bảng “kết quả mong đợi” và mọi đánh dấu “Chưa xác minh” đã được thay bằng kết quả trong `evidence/`.
- **Yêu cầu.** Đối chiếu đề cương và phiếu chấm của spec.
  - Mỗi đối tượng có đủ mục đích, nguyên tắc xử lý, SQL chính, câu lệnh minh họa và kết quả.
  - Đã kiểm tra lại số bảng, số hình được tham chiếu sau khi đánh số.
- **Biên tập.**
  - Rà soát ngữ và trình bày; ngắt các dòng mã dưới 80 ký tự.
  - Dòng bảng không bị tách qua trang; đoạn mã đến 28 dòng không bị tách trang.
  - Bản PDF xuất từ Word (60 trang) được kiểm tra trực quan từng trang, kể cả sau khi cập nhật dữ liệu ngày 06/12/2026.

## 6. Cách tạo lại báo cáo

```bash
pip install python-docx
python docs/report/generate_report.py   # ghi docs/report/BTL2_CGV_Report.docx
```

- Mở tệp `.docx` trong Word và cập nhật trường (chọn toàn bộ, nhấn F9) để làm mới mục lục.
- Bảng 2.1, Bảng 2.5 và Phụ lục C được đọc từ `sql/` mỗi lần chạy. Các nội dung khác, gồm số liệu lấy từ `evidence/`, nằm trong script; khi chạy lại kiểm thử, cần cập nhật script bằng tay.
- `figures/make_figures.mjs` sinh `schema_diagram.png` (phân tích `01_schema.sql`) và `architecture.png`. Script dùng Graphviz qua `@viz-js/viz` và `@resvg/resvg-js`.
- Ảnh `ui_*.png` được chụp bằng `evidence/take_screenshots*.mjs`. Cần có backend nối với MySQL và frontend ở chế độ live.
- `logo_bk.png` được tách từ logo trên trang bìa của tệp PDF BTL1.

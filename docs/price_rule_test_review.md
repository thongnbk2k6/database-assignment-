# Review trigger giá chồng lấn và function giá vé

Ngày kiểm tra: 21/11/2026 (Asia/Ho_Chi_Minh).

**Kết quả: 114 ca, 113 PASS, 1 FAIL trên MySQL 8.0.46.** Bộ 105 ca SQL
một phiên đều PASS; lỗi được phát hiện ở UPDATE đồng thời tại isolation
`READ COMMITTED`; lỗi đồng thời vẫn để nhóm quyết định hướng xử lý.
Cập nhật 06/12/2026: đã bỏ kiểm tra đầu/cuối từng thêm vào trigger (xem mục
dưới); chạy lại cho cùng kết quả 114/113/1.

## Căn cứ thiết kế và phạm vi kết luận

Đã đọc trực tiếp PDF `L04_N1_CGV_2412661_2413364_2413358_2412677_2411553.pdf`:

| Căn cứ | Quy tắc dùng làm oracle |
|---|---|
| Trang 20, RB15 | Không NULL; đầu nhỏ hơn cuối; cùng cả 4 điều kiện thì không được overlap dù cùng giá; cho phép tiếp giáp; bảo đảm khi INSERT và UPDATE |
| Trang 17 | Giá phụ thuộc loại vé, loại ghế, định dạng, khung giờ và hiệu lực; lưu giá đã mua trên vé, sửa bảng giá không đổi giao dịch cũ |
| Trang 22 | Đối chiếu cột, khóa và quan hệ PRICE_RULE, SEAT_TYPE, TICKET_TYPE |
| Schema hiện có | DATETIME có độ chính xác một giây; giá DECIMAL(12,0) và CHECK > 0; FK/NOT NULL/CHECK là trách nhiệm schema |

PDF cho phép quy ước khoảng nửa mở và công thức RB15 xác nhận tiếp giáp
hợp lệ. Test biên đầu/cuối dùng `[HieuLucTu,HieuLucDen)`. Test function dùng
hai quy ước bổ sung đang có trong implementation: lấy `SHOWTIME.GioBatDau`
để xét hiệu lực; sáng trước 12h, chiều từ 12h đến trước 18h, tối từ 18h.
PASS theo hai quy ước này chưa đủ kết luận nhóm đã chốt đúng chính sách giá.

Chỉ nạp `01_schema.sql`, `02_seed.sql`, `05_triggers_price_rule.sql` và
`06_function_ticket_price.sql` vào database test. Không kiểm thử các procedure
phim, trigger sức chứa, luồng mở đơn/thanh toán hay quyền của tài khoản ứng dụng.

## Kiểm tra khoảng hiệu lực rỗng/ngược

Ngày 21/11/2026 trigger INSERT và UPDATE từng được thêm đoạn báo lỗi
`RB15: HieuLucTu phai nho hon HieuLucDen` khi `HieuLucTu >= HieuLucDen`.
Ngày 06/12/2026 nhóm bỏ đoạn này: điều kiện đã có ở CHECK `chk_price_hieuluc`,
và spec lưu ý ràng buộc kiểm tra được bằng câu lệnh tạo bảng thì không dùng
trigger. Đoạn này cũng làm C94, C95, R21, R22 của `tests/test_cgv.sql` FAIL.
Trigger trở lại bản đã commit: chỉ kiểm tra overlap khi đầu nhỏ hơn cuối,
khoảng sai do CHECK báo lỗi 3819.

T22/T23/T26/T27 kiểm tra lỗi 3819 `chk_price_hieuluc` cho INSERT và UPDATE.
T50–T54 bổ sung phạm vi chưa có giá, sửa riêng đầu hoặc sửa cả hai mốc và
xác nhận không lưu khoảng sai. Tất cả các ca này PASS (chạy lại 06/12/2026). Hai quy tắc khác
nhau có cuối quy tắc trước bằng đầu quy tắc sau vẫn được phép theo RB15.

## Phát hiện cần thảo luận: RB15 bị phá bởi UPDATE đồng thời

**Đã tái hiện hai lần trong quá trình mở rộng bộ test và ở lượt lưu báo cáo cuối.**
Điều kiện: hai writer cùng dùng `READ COMMITTED`. Compose hiện không đặt
isolation riêng; server test mặc định `REPEATABLE READ`, nên cần phân biệt lỗi
có điều kiện này với kết quả chạy cấu hình mặc định.

Tạo một loại vé riêng và hai giá có cùng tổ hợp
`(MaLoaiVe_test, MaLoaiGhe=1, DinhDangChieu='2D', KhungGio='TOI')`:

| Dòng | Khoảng ban đầu | Giá |
|---|---|---|
| A | [2042-01-01, 2042-02-01) | 100000 |
| B | [2042-03-01, 2042-04-01) | 100000 |

Lịch tái hiện trong `test_concurrent` của runner:

1. Hai kết nối đặt `SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED`, rồi BEGIN.
2. A UPDATE dòng A thành `[2043-01-01,2043-02-01)`, giữ chưa commit.
3. B UPDATE dòng B thành `[2043-01-01,2043-02-01)`, rồi COMMIT.
4. A COMMIT.
5. Kết nối kiểm tra đọc dữ liệu đã commit: có **1 cặp overlap**, cả hai dòng cùng giá 100000.

Kỳ vọng theo RB15: không thể lưu cả hai thay đổi; phải từ chối một writer hoặc
tuần tự hóa để writer sau thấy xung đột. Thực tế cả hai commit thành công,
trigger không phát SIGNAL. Phần WHERE so sánh khoảng đúng cho một phiên,
nhưng cơ chế hiện có không ngăn lịch ghi này tại `READ COMMITTED`.

Tác động: database có thể mất tính duy nhất của giá áp dụng. Function hiện
phát hiện nhiều quy tắc khớp và báo lỗi; cơ chế đó tránh chọn tùy một giá nhưng
không sửa được dữ liệu sai và có thể làm bước tra giá không thực hiện được.

Ma trận đã chạy (cả sáu lịch dùng cùng một tổ hợp điều kiện):

| Thao tác của hai writer | REPEATABLE READ | READ COMMITTED |
|---|---|---|
| INSERT dùng AUTO_INCREMENT | PASS: B chờ A, rồi RB15 từ chối B | PASS: B chờ A, rồi RB15 từ chối B |
| INSERT chỉ định PK riêng | PASS: B chờ A, rồi RB15 từ chối B | PASS: B chờ A, rồi RB15 từ chối B |
| UPDATE hai khoảng rời nhau thành cùng khoảng | PASS: B chờ A, rồi RB15 từ chối B | **FAIL: cả hai commit, 1 cặp overlap** |

Đây là kết quả của các lịch cụ thể trên 8.0.46; không khẳng định mọi race
condition tại REPEATABLE READ đều được ngăn. Không suy diễn rằng INSERT luôn
có lỗi chỉ vì không thấy `FOR UPDATE` trong mã nguồn.

Hướng cần nhóm chọn:

- Nếu hỗ trợ writer ở READ COMMITTED: cần cơ chế khóa/tuần tự hóa thống nhất
  theo tổ hợp giá, áp dụng cả INSERT và UPDATE, kể cả UPDATE đổi tổ hợp. Cần
  quyết định thiết kế trước khi sửa trigger hoặc thêm bảng/procedure khóa.
- Nếu chỉ hỗ trợ một writer hoặc giới hạn isolation: ghi rõ điều kiện vận
  hành và bảo đảm mọi đường ghi tuân thủ. Test hiện tại chưa chứng minh chỉ
  đặt REPEATABLE READ là đủ cho mọi lịch ghi.

Tham khảo hành vi isolation của InnoDB:
[Transaction Isolation Levels](https://dev.mysql.com/doc/refman/8.0/en/innodb-transaction-isolation-levels.html).

## Những điểm thiết kế function cần nhóm xác nhận

1. **Thời điểm xét hiệu lực:** giờ bắt đầu suất hay giờ mua vé? PDF mô tả lưu
   đơn giá tại thời điểm mua nhưng chưa xác định rõ mốc chọn PRICE_RULE.
   Ví dụ mua ngày 31/12 cho suất 01/01 khi giá đổi từ 95000 sang 100000:
   function hiện chọn 100000 nếu hiệu lực mới bắt đầu 01/01. Cần nhóm chốt
   kỳ vọng trước khi xem đây là đúng hay sai. Nếu chọn giờ mua thì giao diện
   ba mã đầu vào hiện chưa biểu diễn thời điểm mua tường minh.
2. **Mốc khung giờ:** các ca 11:59:59/12:00 và 17:59:59/18:00 PASS theo
   mốc 12h/18h trong code. PDF chưa nêu các mốc đó.
3. **Suất hủy/lịch sử:** function vẫn trả giá, được ghi nhận trong F10/F36/F42.
   Hợp lý nếu đây là hàm tra giá; nếu dùng nó như bước xác nhận được phép bán
   vé thì luồng gọi cần kiểm tra trạng thái suất riêng.

Trong phạm vi quy ước hiện tại, chưa phát hiện lỗi function qua các ca đã chạy:
thiếu giá báo lỗi; không chọn tùy dòng khi mơ hồ; biên hiệu lực/khung giờ đúng;
không làm tràn DECIMAL 12 chữ số; sửa giá phản ánh ở lần tra sau và không sửa
`TICKET.DonGia` của vé đã bán. Test này không xác nhận luồng phát hành vé tự
gọi function và ghi DonGia đúng, vì luồng đó nằm ngoài tác vụ được review.

## Test đã bổ sung và bằng chứng

- Mở rộng [`tests/price_rule.sql`](../tests/price_rule.sql) từ 70 lên **105 ca**.
  Thêm kiểm tra UPDATE NULL, đổi PK, thay PK kèm khoảng lỗi, overlap/gap một
  giây, các dòng mới tự chồng lấn trong cùng INSERT, UPDATE nhiều dòng và
  tính nguyên tử khi lỗi, mức giá nhỏ nhất/lớn nhất, gap giá, ghế đôi, suất
  hủy, function được gọi lặp trong SELECT, giá vé đã bán và dữ liệu mơ hồ
  cùng giá hoặc có hơn hai quy tắc, gọi lại function sau lỗi.
- Thêm [`tests/run_price_rule.py`](../tests/run_price_rule.py): chạy MySQL
  thật bằng database UUID riêng, kiểm tra seed không overlap, so sánh toàn
  bộ nội dung năm bảng trước/sau SQL và sau các ca đồng thời, chạy sáu lịch
  nhiều phiên. Không đổi SQL production hay dùng mock thay MySQL.
- [`tests/results/price_rule_mysql8.json`](../tests/results/price_rule_mysql8.json)
  lưu từng kết quả, dữ liệu sau hai commit, version/isolation/SQL mode,
  SHA-256 các file SQL/test và xác nhận đã xóa database riêng.

Kết quả chi tiết:

| Nhóm | PASS | FAIL |
|---|---:|---:|
| SQL một phiên (T01–T54, F01–F49, C01–C02) | 105 | 0 |
| Seed và đối chiếu toàn bộ nội dung bảng trước/sau | 3 | 0 |
| Sáu lịch nhiều phiên | 5 | 1 |
| **Tổng** | **113** | **1** |

Runner trả **exit code 1** vì lỗi thật còn tồn tại. Hướng dẫn cài dependency,
biến kết nối và chạy lại ở [docs/price_rule.md](price_rule.md#kiểm-thử-và-kết-quả-thực-tế).

Môi trường kiểm thử: MySQL Community 8.0.46 tải từ kho MySQL chính thức,
chạy trong `/tmp` qua Unix socket riêng, binary logging tắt. Không kết nối
được Docker socket trong phiên này. Kết quả không thay thế kiểm thử quyền
và binary logging trên MySQL triển khai thực tế. Các thay đổi dữ liệu trong
SQL được rollback; database riêng của runner đã được xóa sau chạy. Counter
AUTO_INCREMENT có thể tăng nhưng nội dung các bảng đã được đối chiếu đầy đủ.

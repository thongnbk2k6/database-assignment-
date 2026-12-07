# Giá vé — tác vụ 2.2.1 và 2.4

## Phạm vi và đối chiếu report 1

Triển khai đúng hai tác vụ trong `mytask.md`, dựa trên schema đang có. Không
thay đổi bảng, khóa, dữ liệu mẫu, voucher, tác vụ 2.2.2 hoặc procedure quản lý phim.

Đã đối chiếu PDF `L04_N1_CGV_2412661_2413364_2413358_2412677_2411553.pdf`:

- Trang 17: giá phụ thuộc loại vé, loại ghế, định dạng, khung giờ và khoảng áp
  dụng; giá đã mua được lưu trên vé để giữ nguyên lịch sử giao dịch.
- Trang 20, RB15: hiệu lực không NULL, đầu nhỏ hơn cuối; các khoảng cùng điều
  kiện không được giao nhau, kể cả cùng giá; cho phép hai khoảng tiếp giáp.
- Trang 22: tên cột và quan hệ `PRICE_RULE`, `TICKET_TYPE`, `SEAT_TYPE` tương
  ứng với các bảng hiện có trong `sql/01_schema.sql`.

Schema thực tế là nguồn chuẩn: `MucGia DECIMAL(12,0)`, hiệu lực `DATETIME`,
định dạng thuộc `2D/3D/IMAX/4DX`, khung giờ thuộc `SANG/CHIEU/TOI`. Bảng đã có
NOT NULL, `chk_price_hieuluc`, `chk_price_gia`, CHECK định dạng/khung giờ và
hai FK đến loại vé, loại ghế. Không cần đổi schema hoặc seed.

Report chưa chốt mốc chia khung giờ và việc xét hiệu lực theo giờ đặt hay giờ
chiếu. Đây là hai quy ước được bổ sung trong triển khai, không phải quy định
đã được xác nhận của CGV:

| Nội dung | Chính sách triển khai |
|---|---|
| Thời điểm xét hiệu lực | `SHOWTIME.GioBatDau` |
| Sáng | `00:00:00 <= giờ < 12:00:00` |
| Chiều | `12:00:00 <= giờ < 18:00:00` |
| Tối | `18:00:00 <= giờ < 24:00:00` |
| Hiệu lực | `[HieuLucTu, HieuLucDen)` |
| Giá trả về | Giá vé trước voucher và điểm thưởng |

Các mốc khung giờ phù hợp seed: suất 4 lúc 09:30 dùng giá sáng; suất 5 lúc
12:30 dùng giá chiều; suất 2 lúc 18:00 dùng giá tối. Dùng giờ bắt đầu suất
giúp function chỉ cần ba mã đầu vào, không phải nhận thêm định dạng, khung
giờ hay thời điểm mà caller có thể truyền mâu thuẫn. Nếu nhóm chọn chính sách
giờ đặt vé, phải đổi giao diện để nhận thời điểm xét giá tường minh; không tự
thay bằng `NOW()` vì kết quả kiểm thử và tra giá lịch sử sẽ phụ thuộc ngày chạy.

## 2.2.1 — Trigger chống chồng lấn

File: [`sql/05_triggers_price_rule.sql`](../sql/05_triggers_price_rule.sql).

Hai quy tắc cần so sánh khi cùng bốn điều kiện:

```text
(MaLoaiVe, MaLoaiGhe, DinhDangChieu, KhungGio)
```

Chúng chồng lấn khi:

```text
cu.HieuLucTu < moi.HieuLucDen
AND cu.HieuLucDen > moi.HieuLucTu
```

Dùng dấu `<` và `>` nên `[A,B)` và `[B,C)` không bị xem là giao nhau. Không
so sánh `MucGia`: hai giá bằng nhau vẫn phải tuân theo RB15.

| DML | Khả năng vi phạm | Cách xử lý |
|---|---|---|
| `INSERT` | Thêm khoảng giao với quy tắc đang có | `trg_PriceRule_BeforeInsert_Overlap` |
| `UPDATE` | Đổi hiệu lực hoặc một trong bốn điều kiện thành trùng | `trg_PriceRule_BeforeUpdate_Overlap` |
| Chỉ sửa `MucGia` | Không tạo khoảng mới; cần tránh so với chính mình | Trigger UPDATE loại `OLD.MaQuyTac` |
| `DELETE` | Chỉ bỏ khoảng, không tạo chồng lấn | Không cần trigger DELETE |

Trigger UPDATE loại khóa **OLD**, vì đó là dòng đang nằm trong bảng trước
khi cập nhật, kể cả khi câu UPDATE sửa luôn khóa chính. Các xung đột được báo
bằng `SIGNAL SQLSTATE '45000'`, MySQL errno 1644, thông báo có tiền tố `RB15:`.

Trigger không lặp lại NOT NULL, CHECK và FK. Chỉ kiểm tra overlap khi khoảng
có đầu nhỏ hơn cuối; nếu khoảng rỗng, ngược hoặc NULL thì để constraint hiện
có báo lỗi tương ứng (`chk_price_hieuluc` báo 3819, NOT NULL báo 1048). Khoảng
hiệu lực sai vì vậy không bị che bởi thông báo chồng lấn. Ràng buộc kiểm tra
được bằng câu lệnh tạo bảng thì không đưa vào trigger.

Đầu và cuối bằng nhau **trong cùng một dòng** là không hợp lệ. Cuối của một
quy tắc bằng đầu của quy tắc kế tiếp vẫn hợp lệ theo RB15 (hai khoảng tiếp giáp).

Script chỉ thay thế hai trigger của tác vụ này, có thể chạy lại. Việc cài trigger
không sửa hoặc tự xác nhận toàn bộ dữ liệu cũ. Có thể kiểm tra dữ liệu cũ bằng:

```sql
SELECT a.MaQuyTac AS QuyTacA, b.MaQuyTac AS QuyTacB
FROM PRICE_RULE a
JOIN PRICE_RULE b
  ON a.MaQuyTac < b.MaQuyTac
 AND a.MaLoaiVe = b.MaLoaiVe
 AND a.MaLoaiGhe = b.MaLoaiGhe
 AND a.DinhDangChieu = b.DinhDangChieu
 AND a.KhungGio = b.KhungGio
 AND a.HieuLucTu < b.HieuLucDen
 AND a.HieuLucDen > b.HieuLucTu;
```

Kết quả mong đợi trên seed gốc: không có cặp chồng lấn.

### Giới hạn giao dịch đồng thời

**Trigger không có giao thức tuần tự hóa writer tường minh.** Không nên suy
ra mức bảo đảm đồng thời chỉ từ điều kiện `EXISTS`: hành vi khóa còn phụ thuộc
DML và isolation. Kiểm thử thực tế trên MySQL 8.0.46 đã tái hiện hai UPDATE
cùng commit tạo overlap tại `READ COMMITTED`; các lịch INSERT/UPDATE đã thử
ở `REPEATABLE READ` không tái hiện lỗi. Xem [báo cáo kiểm thử](price_rule_test_review.md)
để biết lịch chạy, bằng chứng và giới hạn kết luận.

Muốn bảo đảm khi nhiều người cùng quản lý giá, cần một giao thức tuần tự hóa
toàn bộ các writer, chẳng hạn khóa một dòng ổn định đại diện cho phạm vi giá
trước khi kiểm tra/ghi, hoặc một hàng đợi ghi duy nhất. Thiết kế khóa phải tính
đến cả INSERT, UPDATE đổi tổ hợp và độ mới của snapshot sau khi chờ khóa; chỉ
thêm một `FOR UPDATE` vào truy vấn tìm xung đột chưa đủ để khẳng định an toàn.
Phần đó chưa được triển khai; bộ SQL kiểm tra một phiên, runner Python bổ sung
kiểm tra nhiều phiên.
Không áp thêm khóa lên bảng thành viên, tạo bảng khóa hay đổi isolation toàn hệ thống.

## 2.4 — Function xác định giá áp dụng

File: [`sql/06_function_ticket_price.sql`](../sql/06_function_ticket_price.sql).

```sql
fn_GiaVeApDung(
    p_MaSuatChieu INT,
    p_MaLoaiGhe INT,
    p_MaLoaiVe INT
) RETURNS DECIMAL(12,0)
```

Ví dụ với seed gốc:

```sql
SELECT fn_GiaVeApDung(8, 1, 1) AS GiaNguoiLon; -- 95000
SELECT fn_GiaVeApDung(8, 1, 2) AS GiaHSSV;     -- 75000
SELECT fn_GiaVeApDung(8, 2, 1) AS GiaGheVIP;   -- 110000
```

Thuật toán:

1. Dùng `IF` từ chối tham số NULL hoặc không dương.
2. Đọc giờ bắt đầu, định dạng từ `SHOWTIME`; báo lỗi nếu không có suất.
3. Kiểm tra loại ghế và loại vé tồn tại.
4. Dùng `IF/ELSEIF` suy ra khung giờ từ giờ bắt đầu suất theo quy ước trên.
5. Mở cursor truy vấn `PRICE_RULE` theo cả bốn điều kiện và
   `HieuLucTu <= GioBatDau AND GioBatDau < HieuLucDen`.
6. Dùng `LOOP/FETCH` đọc giá; handler `NOT FOUND` kết thúc vòng lặp.
7. Không có dòng: báo thiếu giá. Có dòng thứ hai: đóng cursor, báo dữ liệu
   mơ hồ/vi phạm RB15. Chỉ một dòng: trả `MucGia`.

Các lỗi đầu vào, thiếu dữ liệu và nhiều quy tắc đều dùng SQLSTATE `45000`;
không trả 0 hoặc NULL để giả thành một mức giá. Không dùng `LIMIT 1`.

Function khai báo `NOT DETERMINISTIC READS SQL DATA`: cùng đầu vào có thể trả
giá khác khi dữ liệu được sửa. `SQL SECURITY INVOKER` nghĩa là caller cần có
quyền đọc các bảng liên quan và quyền EXECUTE; user root theo Compose có các
quyền này. Script không tự bật `log_bin_trust_function_creators` hoặc thay đổi
cấu hình GLOBAL. Với tài khoản ít quyền hơn, việc tạo function còn phụ thuộc
quyền và cấu hình binary logging của server.

Cursor đáp ứng yêu cầu bài tập. Trong ứng dụng thực tế, một truy vấn tổng hợp
`COUNT(*)` và lấy giá trong cùng truy vấn có thể ngắn hơn. Ở đây cursor chỉ
đọc tập ứng viên và dừng khi phát hiện mơ hồ, tránh truy vấn lại từng dòng.

Đây là function tra giá, không phải tạo đơn: không tự ghi `TICKET`, không
kiểm tra suất còn mở bán, không đổi giá của vé đã bán và không kiểm tra một
ghế cụ thể thuộc phòng nào. Có thể dùng để tra suất lịch sử hoặc suất bị hủy;
kiểm tra điều kiện bán vé thuộc luồng mở đơn của nhóm.

## Cài vào Docker đang có database

Chạy tại thư mục project trong WSL. MySQL cần sẵn sàng và database đã nạp
`01_schema.sql`, `02_seed.sql`. Không chạy lại schema vì file đó DROP database.

```bash
docker compose exec -T mysql mysql -uroot -proot cgv_db < sql/05_triggers_price_rule.sql
docker compose exec -T mysql mysql -uroot -proot cgv_db < sql/06_function_ticket_price.sql
```

Với volume hoàn toàn mới, Compose hiện có tự nạp các file SQL theo tên,
gồm cả `05` và `06`. Với volume đã có dữ liệu, restart không tự nạp file mới;
dùng hai lệnh trên. Không cần `docker compose down -v`.

## Kiểm thử và kết quả thực tế

Đối chiếu PDF và kết quả chi tiết: [báo cáo review](price_rule_test_review.md).
Bằng chứng máy đọc được: [`tests/results/price_rule_mysql8.json`](../tests/results/price_rule_mysql8.json).

Bộ SQL [`tests/price_rule.sql`](../tests/price_rule.sql) có **105 ca**: 54 ca
trigger, 49 ca function và 2 ca hoàn tác. Kết quả thực chạy MySQL **8.0.46**:
**105 PASS, 0 FAIL**. Bộ test giữ các quy ước giờ chiếu, chia khung giờ như mô
tả ở trên; đây chưa phải các chính sách được PDF chốt đầy đủ.

| Nhóm | Nội dung được kiểm tra |
|---|---|
| T01–T31 | Giao trái/phải, bao/nằm trong, cùng giá, tiếp giáp, từng điều kiện, INSERT/UPDATE, NULL/CHECK, rollback INSERT nhiều dòng, DELETE |
| T32–T49 | UPDATE NULL, đổi PK, PK và hiệu lực cùng đổi, overlap một giây, gap một giây, hai dòng mới tự trùng, UPDATE nhiều dòng và rollback nguyên statement, trùng đầu/cuối |
| T50–T54 | INSERT khoảng rỗng/ngược ở phạm vi chưa có giá; UPDATE mốc đầu hoặc cả hai mốc thành bằng nhau: CHECK báo 3819, trigger không báo nhầm overlap; xác nhận không lưu dữ liệu lỗi |
| F01–F37 | Các loại vé/ghế/định dạng, thiếu giá, đầu vào sai, mã không tồn tại, biên hiệu lực, biên khung giờ, giá lịch sử, dữ liệu mơ hồ |
| F38–F49 | Giá 1 và 999999999999, gap giữa hai giá, ghế đôi, suất hủy theo quy ước, gọi lặp trong SELECT, sửa giá và giữ DonGia vé cũ, 2–3 quy tắc cùng khớp kể cả cùng giá, gọi lại sau lỗi |
| C01–C02 | Hoàn tác dữ liệu, bỏ bảng tạm và tra lại giá thật |

Chỉ chạy bộ SQL trên database mẫu đã có schema, seed, trigger và function:

```bash
docker compose exec -T mysql mysql -uroot -proot --table cgv_db < tests/price_rule.sql
```

Runner [`tests/run_price_rule.py`](../tests/run_price_rule.py) tạo database
`cgv_price_test_<uuid>` riêng, nạp schema/seed và hai script giá vé vào đó,
chạy bộ SQL, kiểm tra toàn bộ nội dung 5 bảng liên quan và 6 lịch giao dịch đồng
thời. Runner luôn thử xóa database riêng trong `finally`, không nạp schema vào
`cgv_db` thật và không đổi isolation hay cấu hình GLOBAL. Tài khoản cần quyền
tạo/xóa database, tạo routine/trigger và truy cập các bảng trong database test.

```bash
python3 -m venv /tmp/cgv-price-venv
/tmp/cgv-price-venv/bin/pip install -r tests/requirements.txt
MYSQL_HOST=127.0.0.1 MYSQL_PORT=3306 MYSQL_USER=root MYSQL_PASSWORD=root \
  /tmp/cgv-price-venv/bin/python tests/run_price_rule.py \
  --report /tmp/cgv-price-review.json
```

Có thể dùng `MYSQL_UNIX_SOCKET` thay TCP. Runner trả mã **0** khi tất cả PASS,
**1** nếu assertion FAIL, **2** nếu lỗi kết nối/setup/thực thi/cleanup. Lỗi đã
biết vẫn là FAIL thật, không được đổi thành expected failure để làm xanh test.

Kết quả runner đã quan sát: **114 ca, 113 PASS, 1 FAIL**. FAIL là `RACE UPDATE
READ COMMITTED`: cả A và B commit, bảng có 1 cặp overlap. Kết quả này là bằng
chứng cho cấu hình và lịch chạy đã ghi, không phải chứng minh mọi lịch đồng
thời tại isolation khác đều an toàn.

Trong phiên review, Docker socket không truy cập được và TCP 3306 không có
server. Đã dùng MySQL 8.0.46 chính thức chạy riêng trong `/tmp`, chỉ mở Unix
socket, binary logging tắt; schema/database ứng dụng không bị thay đổi. Điều
kiện tạo function khi binary logging bật vẫn cần xác minh trên server đích.

### Dữ liệu thử và hoàn tác

- Các ca trigger tạo loại ghế/loại vé riêng bằng UUID, dùng khoảng năm 2029–2041.
- Các ca biên function thêm giá năm 2031–2032 cho các loại thử, tạm sửa thời gian
  suất 8 trong cùng transaction. Tất cả các thay đổi này đều ROLLBACK.
- Các ca mơ hồ F37, F47–F49 cần dữ liệu mà trigger bình thường sẽ cấm. Sau rollback, script
  tạo **bảng tạm** `PRICE_RULE AS SELECT * FROM PRICE_RULE`, bổ sung một giá
  trùng vào bản sao. MySQL cho phép bảng tạm che bảng cùng tên trong phiên.
  Function được kiểm tra với bản sao này, rồi bảng tạm được xóa. Không tắt
  hoặc DROP trigger, không chèn dữ liệu lỗi vào bảng thật.
- Bảng kết quả tạm dùng MEMORY để giữ kết quả qua ROLLBACK. Hai procedure
  hỗ trợ test được xóa khi thành công. Nếu script dừng, chạy lại sẽ thay thế
  các procedure hỗ trợ; session đóng sẽ xóa các bảng tạm.
- Handler lỗi ngoài dự kiến ROLLBACK và bỏ bảng tạm che `PRICE_RULE` trước
  khi báo lại lỗi. Không có DELETE hàng loạt hoặc tắt FK/CHECK để cleanup.
- AUTO_INCREMENT có thể tăng dù dữ liệu được rollback, nên số mã sau test
  có thể có khoảng trống; nội dung dữ liệu mẫu được giữ nguyên.
- Chạy trên kết nối riêng vì tạo/xóa routine gây implicit commit. Không chạy
  trong một phiên đang có transaction công việc khác cần giữ.

## Tài liệu MySQL đối chiếu

- [Cursor và thứ tự DECLARE](https://dev.mysql.com/doc/refman/8.0/en/cursors.html).
- [Stored function và binary logging](https://dev.mysql.com/doc/refman/8.0/en/stored-programs-logging.html).
- [Consistent nonlocking reads](https://dev.mysql.com/doc/refman/8.0/en/innodb-consistent-read.html).
- [Bảng tạm và việc che bảng cùng tên](https://dev.mysql.com/doc/refman/8.0/en/create-temporary-table.html).
- [Các lệnh gây implicit commit](https://dev.mysql.com/doc/refman/8.0/en/implicit-commit.html).

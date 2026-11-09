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
có báo lỗi tương ứng. Khoảng hiệu lực sai vì vậy không bị che bởi thông báo
chồng lấn.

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

**Hai trigger dùng phép đọc `EXISTS` thông thường; không bảo đảm chống chồng
lấn giữa mọi giao dịch đồng thời.** Ví dụ, hai phiên có thể cùng kiểm tra một
tổ hợp chưa có quy tắc và không nhìn thấy bản ghi chưa commit của phiên kia.
Không có UNIQUE/CHECK hiện tại nào biểu diễn được việc hai khoảng giao nhau.

Muốn bảo đảm khi nhiều người cùng quản lý giá, cần một giao thức tuần tự hóa
toàn bộ các writer, chẳng hạn khóa một dòng ổn định đại diện cho phạm vi giá
trước khi kiểm tra/ghi, hoặc một hàng đợi ghi duy nhất. Thiết kế khóa phải tính
đến cả INSERT, UPDATE đổi tổ hợp và độ mới của snapshot sau khi chờ khóa; chỉ
thêm một `FOR UPDATE` vào truy vấn tìm xung đột chưa đủ để khẳng định an toàn.
Phần đó nằm ngoài triển khai hiện tại; bộ test bên dưới kiểm tra một phiên.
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

File: [`tests/price_rule.sql`](../tests/price_rule.sql). Chạy trong một kết nối
mới, trên database mẫu của project, sau khi cài hai script:

```bash
docker compose exec -T mysql mysql -uroot -proot --table cgv_db < tests/price_rule.sql
```

Script tự bắt các lỗi dự kiến, đối chiếu errno/thông báo, in từng ca cùng
`Expected`, `Actual`, `PASS/FAIL`, rồi in tổng `Total/Passed/Failed`. Ca thất
bại khiến script báo lỗi cuối cùng; không dùng tùy chọn client `--force`.

| Ca | Nội dung | Kỳ vọng | Kết quả MySQL thực tế |
|---|---|---|---|
| T01 | Thêm quy tắc hợp lệ | Thành công | Chưa chạy |
| T02–T06 | Trùng hoàn toàn/cùng giá, giao trái/phải, nằm trong/bao ngoài | Lỗi 1644, `RB15:` | Chưa chạy |
| T07–T08 | Tiếp giáp trước và sau | Thành công | Chưa chạy |
| T09–T12 | Khác từng điều kiện trong bốn điều kiện giá | Thành công | Chưa chạy |
| T13–T17 | UPDATE thời gian hoặc từng điều kiện gây trùng | Lỗi 1644, `RB15:` | Chưa chạy |
| T18–T21 | Sửa giá, không sửa gì, sửa khoảng hợp lệ và kiểm tra trạng thái | Thành công, trạng thái đúng | Chưa chạy |
| T22–T27 | Khoảng rỗng/ngược/NULL khi INSERT hoặc UPDATE | CHECK 3819 hoặc NOT NULL 1048 | Chưa chạy |
| T28–T29 | INSERT nhiều dòng, một dòng lỗi | Từ chối cả statement, không lưu dòng đầu | Chưa chạy |
| T30–T31 | DELETE và đối chiếu đã xóa | Thành công | Chưa chạy |
| F01–F10 | Người lớn, HSSV, trẻ em, VIP, sáng/chiều/tối, 2D/3D/IMAX/4DX | Đúng giá seed | Chưa chạy |
| F11 | Các mã tồn tại nhưng không có bảng giá phù hợp | Lỗi thiếu giá | Chưa chạy |
| F12–F20 | NULL, 0, âm cho từng tham số | Lỗi đầu vào | Chưa chạy |
| F21–F23 | Mã không tồn tại | Lỗi đúng loại dữ liệu thiếu | Chưa chạy |
| F24–F29 | Trước/đúng đầu, trước/đúng chỗ chuyển giá, trước/đúng cuối | Thiếu giá / 123000 / 124000 theo khoảng | Chưa chạy |
| F30–F35 | 00:00, 11:59:59, 12:00, 17:59:59, 18:00, 23:59:59 | 70000/70000/80000/80000/95000/95000 | Chưa chạy |
| F36 | Suất ở năm 2025 | Giá cũ 90000, không phụ thuộc NOW | Chưa chạy |
| F37 | Hai quy tắc phù hợp | Lỗi mơ hồ, không lấy tùy một dòng | Chưa chạy |
| C01–C02 | Sau rollback và bỏ bảng tạm | Dữ liệu khôi phục, giá thật 95000 | Chưa chạy |

Tổng cộng **70 ca**. `Total=70, Passed=70, Failed=0` là **kỳ vọng**, chưa phải
kết quả quan sát được trong phiên triển khai này.

**Trạng thái xác minh:** chưa thực thi SQL trên MySQL. Docker CLI có sẵn nhưng
`docker compose ps` và `docker compose exec` đều không truy cập được
`/var/run/docker.sock` (`permission denied`), kể cả lần thử quyền thực thi mở
rộng. Môi trường cũng không có `mysql`/`mysqld` độc lập; kết nối TCP MySQL từ
phiên này không được phép. Vì vậy chưa xác nhận phiên bản server thực chạy,
cú pháp qua server, hay kết quả PASS/FAIL. Không ghi nhận các ca là đã PASS.

Kiểm tra ngoại tuyến đã thực hiện bằng Python trên các file hiện có:

- 13 quy tắc giá trong seed: không có cặp chồng lấn cùng điều kiện.
- 70 tên ca kiểm thử: đủ số lượng và không trùng tên.
- 10 giá kỳ vọng F01–F10: khớp dữ liệu seed theo chính sách giờ đã chọn.
- Cả 13 `TICKET.DonGia` mẫu: khớp quy tắc giá và giờ suất tương ứng.
- Ba file SQL mới: chuỗi ký tự đóng/mở cân bằng, không có trailing whitespace.

Đây là kết quả đối chiếu file và dữ liệu, không thay thế việc chạy trigger,
cursor, handler và bộ kiểm thử trên MySQL.

### Dữ liệu thử và hoàn tác

- Các ca trigger tạo loại ghế/loại vé riêng bằng UUID, dùng khoảng năm 2030.
- Các ca biên function thêm giá năm 2031 cho các loại thử, tạm sửa thời gian
  suất 8 trong cùng transaction. Tất cả các thay đổi này đều ROLLBACK.
- Ca mơ hồ cần dữ liệu mà trigger bình thường sẽ cấm. Sau rollback, script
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

/**
 * Bộ giả lập API (mock) — dùng khi VITE_USE_MOCK=true.
 * Mục đích: frontend chạy/demo độc lập khi backend (phần của Thông) chưa xong.
 * Dữ liệu lấy từ 02_seed.sql; luật kiểm tra và thông báo lỗi bám đúng
 * sp_ThemPhim / sp_SuaPhim / sp_XoaPhim / sp_SearchMovies / sp_ThongKeLapDayGhe / fn_GiaVeApDung
 * và trigger RB15 / CHECK của PRICE_RULE.
 * Dữ liệu chỉ nằm trong bộ nhớ: tải lại trang là về như seed.
 */
import seed from './MockData.json';

const db = JSON.parse(JSON.stringify(seed));
const AGES = ['P', 'K', 'T13', 'T16', 'T18'];
const STATUSES = ['SAP_CHIEU', 'DANG_CHIEU', 'NGUNG_CHIEU'];

/** Lỗi nghiệp vụ giả lập SIGNAL SQLSTATE '45000' */
class MockSqlError extends Error {
  constructor(message, status = 400) {
    super(message);
    this.status = status;
  }
}
const fail = (message, status) => { throw new MockSqlError(message, status); };

/** So khớp không phân biệt hoa/thường và dấu (giống utf8mb4_unicode_ci) */
const fold = (text) => String(text ?? '')
  .normalize('NFD').replace(/[̀-ͯ]/g, '')
  .replace(/đ/g, 'd').replace(/Đ/g, 'D').toLowerCase().trim();

const genreName = (id) => db.genres.find((g) => g.MaTheLoai === id)?.TenTheLoai;
const toInt = (v) => (v === undefined || v === null || v === '' ? null : Number(v));

function searchMovies({ keyword, genreId, cinemaId, date }) {
  const kw = fold(keyword);
  const gId = toInt(genreId);
  const cId = toInt(cinemaId);
  return db.movies
    .filter((m) => !kw || fold(m.TenPhim).includes(kw))
    .filter((m) => !gId || m.DsTheLoai.includes(gId))
    .filter((m) => (!cId && !date) || db.showtimes.some((s) =>
      s.MaPhim === m.MaPhim && s.TrangThai === 'MO_BAN'
      && (!cId || s.MaRap === cId)
      && (!date || s.GioBatDau.slice(0, 10) === date)))
    .map((m) => ({
      MaPhim: m.MaPhim,
      TenPhim: m.TenPhim,
      TheLoai: m.DsTheLoai.map(genreName).sort((a, b) => a.localeCompare(b, 'vi')).join(', '),
      ThoiLuong: m.ThoiLuong,
      GioiHanDoTuoi: m.GioiHanDoTuoi,
      NgonNgu: m.NgonNgu,
      NgayKhoiChieu: m.NgayKhoiChieu,
      TrangThaiChieu: m.TrangThaiChieu,
      DaoDien: m.DaoDien
    }))
    .sort((a, b) => b.NgayKhoiChieu.localeCompare(a.NgayKhoiChieu) || a.TenPhim.localeCompare(b.TenPhim, 'vi'));
}

/** Kiểm tra dữ liệu phim theo đúng thứ tự và thông báo của sp_ThemPhim / sp_SuaPhim */
function validateMovie(body, { isCreate, id }) {
  const ten = body.TenPhim?.trim();
  if (!ten) fail('Tên phim không được để trống');
  const thoiLuong = toInt(body.ThoiLuong);
  if (thoiLuong === null || !(thoiLuong > 0)) fail('Thời lượng phim phải lớn hơn 0');
  if (!body.NgayKhoiChieu) fail('Ngày khởi chiếu không được để trống');
  if (!body.NgonNgu?.trim()) fail('Ngôn ngữ không được để trống');
  const age = body.GioiHanDoTuoi ?? (isCreate ? 'P' : null);
  if (age !== null && !AGES.includes(age)) fail('Giới hạn độ tuổi phải là P, K, T13, T16 hoặc T18');
  const status = body.TrangThaiChieu ?? (isCreate ? 'SAP_CHIEU' : null);
  if (status !== null && !STATUSES.includes(status)) fail('Trạng thái chiếu phải là SAP_CHIEU, DANG_CHIEU hoặc NGUNG_CHIEU');
  if (isCreate && db.movies.some((m) => m.TenPhim === ten && m.NgayKhoiChieu === body.NgayKhoiChieu)) {
    fail('Phim đã tồn tại (trùng tên và ngày khởi chiếu)');
  }
  const genres = body.DsTheLoai;
  if (isCreate || genres) {
    if (!Array.isArray(genres) || genres.length === 0) fail('Phim phải thuộc ít nhất một thể loại');
    if (genres.some((g) => !genreName(g))) fail('Có thể loại không tồn tại trong bảng GENRE');
  }
  if ((body.DsDienVien ?? []).some((a) => String(a).trim().length > 100)) fail('Tên diễn viên dài quá 100 ký tự');
  if (!isCreate) {
    const old = db.movies.find((m) => m.MaPhim === id);
    if (!old) fail('Phim không tồn tại');
    if (db.movies.some((m) => m.TenPhim === ten && m.NgayKhoiChieu === body.NgayKhoiChieu && m.MaPhim !== id)) {
      fail('Đã có phim khác trùng tên và ngày khởi chiếu');
    }
    if (thoiLuong !== old.ThoiLuong && db.showtimes.some((s) => s.MaPhim === id && s.TrangThai === 'MO_BAN')) {
      fail('Không đổi thời lượng khi phim còn suất chiếu đang mở bán');
    }
  }
  return { ten, thoiLuong, age, status };
}

function saveMovie(body, id) {
  const isCreate = id === undefined;
  const { ten, thoiLuong, age, status } = validateMovie(body, { isCreate, id });
  const actors = body.DsDienVien ? [...new Set(body.DsDienVien.map((a) => String(a).trim()).filter(Boolean))] : null;
  const fields = {
    TenPhim: ten,
    ThoiLuong: thoiLuong,
    NgayKhoiChieu: body.NgayKhoiChieu,
    NgonNgu: body.NgonNgu.trim(),
    NoiDungTomTat: body.NoiDungTomTat || null,
    Trailer: body.Trailer || null,
    Poster: body.Poster || null,
    DaoDien: body.DaoDien || null
  };
  if (isCreate) {
    const MaPhim = Math.max(0, ...db.movies.map((m) => m.MaPhim)) + 1;
    db.movies.push({ MaPhim, ...fields, GioiHanDoTuoi: age, TrangThaiChieu: status, DsTheLoai: [...new Set(body.DsTheLoai)], DsDienVien: actors ?? [] });
    return { MaPhim };
  }
  const movie = db.movies.find((m) => m.MaPhim === id);
  Object.assign(movie, fields);
  if (age) movie.GioiHanDoTuoi = age;
  if (status) movie.TrangThaiChieu = status;
  if (body.DsTheLoai) movie.DsTheLoai = [...new Set(body.DsTheLoai)];
  if (actors) movie.DsDienVien = actors;
  return { MaPhim: id };
}

function deleteMovie(id) {
  const index = db.movies.findIndex((m) => m.MaPhim === id);
  if (index < 0) fail('Phim không tồn tại');
  if (db.showtimes.some((s) => s.MaPhim === id)) fail('Phim đã có suất chiếu, không thể xóa. Hãy đổi trạng thái thành NGUNG_CHIEU');
  if (db.reviewMovieIds.includes(id)) fail('Phim đã có đánh giá của khách hàng, không thể xóa');
  db.movies.splice(index, 1);
  return { MaPhim: id };
}

function occupancy({ month, year, movieId, minRate }) {
  const thang = toInt(month); const nam = toInt(year); const maPhim = toInt(movieId); const nguong = toInt(minRate);
  if (thang !== null && (thang < 1 || thang > 12)) fail('Tháng phải nằm trong khoảng 1 đến 12');
  if (thang !== null && nam === null) fail('Đã chọn tháng thì phải chọn năm');
  if (nam !== null && (nam < 2000 || nam > 2100)) fail('Năm phải nằm trong khoảng 2000 đến 2100');
  if (nguong !== null && (nguong < 0 || nguong > 100)) fail('Tỷ lệ lấp đầy tối thiểu phải từ 0 đến 100 (%)');
  if (maPhim !== null && !db.movies.some((m) => m.MaPhim === maPhim)) fail('Phim cần thống kê không tồn tại');
  return db.showtimes
    .filter((s) => s.TrangThai !== 'HUY')
    .filter((s) => nam === null || Number(s.GioBatDau.slice(0, 4)) === nam)
    .filter((s) => thang === null || Number(s.GioBatDau.slice(5, 7)) === thang)
    .filter((s) => maPhim === null || s.MaPhim === maPhim)
    .map((s) => ({
      MaSuatChieu: s.MaSuatChieu,
      MaPhim: s.MaPhim,
      TenPhim: db.movies.find((m) => m.MaPhim === s.MaPhim)?.TenPhim ?? `Phim #${s.MaPhim}`,
      TenRap: s.TenRap,
      SoPhong: s.SoPhong,
      LoaiPhong: s.LoaiPhong,
      GioBatDau: s.GioBatDau,
      DinhDangChieu: s.DinhDangChieu,
      TrangThai: s.TrangThai,
      SucChua: s.SucChua,
      SoGheDaBan: s.SoGheDaBan,
      SoGheDangGiu: s.SoGheDangGiu,
      TyLeLapDay: Math.round(((s.SoGheDaBan + s.SoGheDangGiu) / s.SucChua) * 10000) / 100
    }))
    .filter((r) => r.TyLeLapDay >= (nguong ?? 0))
    .sort((a, b) => b.TyLeLapDay - a.TyLeLapDay || a.GioBatDau.localeCompare(b.GioBatDau));
}

/* ---------------- PRICE_RULE (trigger RB15, CHECK, fn_GiaVeApDung) ---------------- */
const FORMATS = ['2D', '3D', 'IMAX', '4DX'];
const SLOTS = ['SANG', 'CHIEU', 'TOI'];
const seatTypeName = (id) => db.allSeatTypes.find((s) => s.MaLoaiGhe === id)?.TenLoaiGhe;
const ticketTypeName = (id) => db.allTicketTypes.find((t) => t.MaLoaiVe === id)?.TenLoaiVe;
/** Chuẩn hóa 'YYYY-MM-DD HH:mm[:ss]' để so sánh chuỗi như DATETIME */
const toDateTime = (v) => (v ? (v.length === 16 ? `${v}:00` : v.length === 10 ? `${v} 00:00:00` : v) : null);

const withNames = (r) => ({ ...r, TenLoaiGhe: seatTypeName(r.MaLoaiGhe), TenLoaiVe: ticketTypeName(r.MaLoaiVe) });

function listPriceRules({ format, timeSlot, seatTypeId, ticketTypeId, activeAt }) {
  const at = toDateTime(activeAt);
  return db.priceRules
    .filter((r) => !format || r.DinhDangChieu === format)
    .filter((r) => !timeSlot || r.KhungGio === timeSlot)
    .filter((r) => !toInt(seatTypeId) || r.MaLoaiGhe === toInt(seatTypeId))
    .filter((r) => !toInt(ticketTypeId) || r.MaLoaiVe === toInt(ticketTypeId))
    .filter((r) => !at || (r.HieuLucTu <= at && at < r.HieuLucDen))
    .sort((a, b) => FORMATS.indexOf(a.DinhDangChieu) - FORMATS.indexOf(b.DinhDangChieu)
      || SLOTS.indexOf(a.KhungGio) - SLOTS.indexOf(b.KhungGio)
      || a.MaLoaiGhe - b.MaLoaiGhe || a.MaLoaiVe - b.MaLoaiVe
      || a.HieuLucTu.localeCompare(b.HieuLucTu))
    .map(withNames);
}

/** Thứ tự kiểm tra giống MySQL: BEFORE trigger (RB15) chạy trước NOT NULL/CHECK/FK; trigger bỏ qua khoảng rỗng/ngược */
function savePriceRule(body, id) {
  const isCreate = id === undefined;
  if (!isCreate && !db.priceRules.some((r) => r.MaQuyTac === id)) fail('Không tìm thấy quy tắc giá', 404);
  const rule = {
    DinhDangChieu: body.DinhDangChieu || null,
    KhungGio: body.KhungGio || null,
    HieuLucTu: toDateTime(body.HieuLucTu),
    HieuLucDen: toDateTime(body.HieuLucDen),
    MucGia: toInt(body.MucGia),
    MaLoaiGhe: toInt(body.MaLoaiGhe),
    MaLoaiVe: toInt(body.MaLoaiVe)
  };
  if (rule.HieuLucTu && rule.HieuLucDen && rule.HieuLucTu < rule.HieuLucDen) {
    const conflicts = db.priceRules.filter((r) => r.MaQuyTac !== id
      && r.MaLoaiVe === rule.MaLoaiVe && r.MaLoaiGhe === rule.MaLoaiGhe
      && r.DinhDangChieu === rule.DinhDangChieu && r.KhungGio === rule.KhungGio
      && r.HieuLucTu < rule.HieuLucDen && r.HieuLucDen > rule.HieuLucTu);
    if (conflicts.length) {
      const err = new MockSqlError('RB15: Quy tac gia bi chong lan trong cung dieu kien ap dung');
      err.details = { conflicts: conflicts.map(withNames) };
      throw err;
    }
  }
  for (const [k, v] of Object.entries(rule)) {
    if (v === null || Number.isNaN(v)) fail(`Dữ liệu không hợp lệ: Column '${k}' cannot be null`);
  }
  const check = (ok, name) => ok || fail(`Dữ liệu không hợp lệ: Check constraint '${name}' is violated.`);
  check(FORMATS.includes(rule.DinhDangChieu), 'chk_price_dd');
  check(SLOTS.includes(rule.KhungGio), 'chk_price_khung');
  check(rule.HieuLucTu < rule.HieuLucDen, 'chk_price_hieuluc');
  check(rule.MucGia > 0, 'chk_price_gia');
  if (!seatTypeName(rule.MaLoaiGhe)) fail('Vi phạm ràng buộc khóa ngoại: fk_price_seattype', 409);
  if (!ticketTypeName(rule.MaLoaiVe)) fail('Vi phạm ràng buộc khóa ngoại: fk_price_tickettype', 409);

  if (isCreate) {
    const MaQuyTac = Math.max(0, ...db.priceRules.map((r) => r.MaQuyTac)) + 1;
    db.priceRules.push({ MaQuyTac, ...rule });
    return { MaQuyTac };
  }
  Object.assign(db.priceRules.find((r) => r.MaQuyTac === id), rule);
  return { MaQuyTac: id };
}

function deletePriceRule(id) {
  const index = db.priceRules.findIndex((r) => r.MaQuyTac === id);
  if (index < 0) fail('Không tìm thấy quy tắc giá', 404);
  db.priceRules.splice(index, 1);
  return { MaQuyTac: id };
}

/** Giả lập fn_GiaVeApDung: hiệu lực xét tại giờ bắt đầu suất, khung giờ SANG < 12h ≤ CHIEU < 18h ≤ TOI */
function fnGiaVeApDung(showtimeId, seatTypeId, ticketTypeId) {
  if (!(showtimeId > 0) || !(seatTypeId > 0) || !(ticketTypeId > 0)) {
    fail('MaSuatChieu, MaLoaiGhe va MaLoaiVe phai la so nguyen duong');
  }
  const s = db.showtimes.find((x) => x.MaSuatChieu === showtimeId);
  if (!s) fail('Suat chieu khong ton tai');
  if (!seatTypeName(seatTypeId)) fail('Loai ghe khong ton tai');
  if (!ticketTypeName(ticketTypeId)) fail('Loai ve khong ton tai');
  const hour = Number(s.GioBatDau.slice(11, 13));
  const slot = hour < 12 ? 'SANG' : hour < 18 ? 'CHIEU' : 'TOI';
  const matches = db.priceRules.filter((r) => r.MaLoaiVe === ticketTypeId && r.MaLoaiGhe === seatTypeId
    && r.DinhDangChieu === s.DinhDangChieu && r.KhungGio === slot
    && r.HieuLucTu <= s.GioBatDau && s.GioBatDau < r.HieuLucDen);
  if (matches.length === 0) fail('Khong co quy tac gia phu hop');
  if (matches.length > 1) fail('Co nhieu quy tac gia phu hop; du lieu vi pham RB15');
  return matches[0].MucGia;
}

/** Ma trận giá tính lại từ priceRules để thêm/sửa quy tắc thấy ngay ở chi tiết suất chiếu */
function priceMatrix(id) {
  return db.seatTypes.flatMap((st) => db.ticketTypes.map((tt) => {
    const cell = { MaLoaiGhe: st.MaLoaiGhe, TenLoaiGhe: st.TenLoaiGhe, MaLoaiVe: tt.MaLoaiVe, TenLoaiVe: tt.TenLoaiVe };
    try {
      return { ...cell, Gia: fnGiaVeApDung(id, st.MaLoaiGhe, tt.MaLoaiVe), Loi: null };
    } catch (err) {
      return { ...cell, Gia: null, Loi: err.message };
    }
  }));
}

function showtimeDetail(id) {
  const s = db.showtimes.find((x) => x.MaSuatChieu === id);
  if (!s) fail('Không tìm thấy suất chiếu', 404);
  const m = db.movies.find((x) => x.MaPhim === s.MaPhim) ?? {};
  return {
    ...s,
    TenPhim: m.TenPhim, ThoiLuong: m.ThoiLuong, GioiHanDoTuoi: m.GioiHanDoTuoi, Poster: m.Poster,
    BangGia: priceMatrix(id),
    DanhSachLoaiGhe: db.seatTypes,
    DanhSachLoaiVe: db.ticketTypes
  };
}

/** Bảng định tuyến: [method, regex, handler(match, params, body)] — khớp đúng hợp đồng API trong docs/BackendApiSpec.md */
const routes = [
  ['get', /^\/genres$/, () => db.genres],
  ['get', /^\/cinemas$/, () => db.cinemas],
  ['get', /^\/movies\/options$/, () => db.movies.map(({ MaPhim, TenPhim }) => ({ MaPhim, TenPhim })).sort((a, b) => a.TenPhim.localeCompare(b.TenPhim, 'vi'))],
  ['get', /^\/movies$/, (_, p) => searchMovies(p)],
  ['get', /^\/movies\/(\d+)$/, ([, id]) => {
    const m = db.movies.find((x) => x.MaPhim === Number(id));
    return m ? JSON.parse(JSON.stringify(m)) : fail('Không tìm thấy phim', 404);
  }],
  ['post', /^\/movies$/, (_, __, body) => saveMovie(body)],
  ['put', /^\/movies\/(\d+)$/, ([, id], __, body) => saveMovie(body, Number(id))],
  ['delete', /^\/movies\/(\d+)$/, ([, id]) => deleteMovie(Number(id))],
  ['get', /^\/showtimes$/, (_, p) => {
    if (!toInt(p.cinemaId)) fail('Vui lòng chọn rạp hợp lệ');
    return db.showtimes
      .filter((s) => s.TrangThai === 'MO_BAN' && s.MaRap === toInt(p.cinemaId) && s.GioBatDau.slice(0, 10) === p.date)
      .map(({ MaSuatChieu, GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, TenRap, LoaiPhong }) =>
        ({ MaSuatChieu, GioBatDau, DinhDangChieu, TrangThai, MaPhim, MaRap, SoPhong, TenRap, LoaiPhong }));
  }],
  ['get', /^\/showtimes\/(\d+)\/detail$/, ([, id]) => showtimeDetail(Number(id))],
  ['get', /^\/statistics\/occupancy$/, (_, p) => occupancy(p)],
  ['get', /^\/seat-types$/, () => db.allSeatTypes],
  ['get', /^\/ticket-types$/, () => db.allTicketTypes],
  ['get', /^\/price-rules$/, (_, p) => listPriceRules(p)],
  ['get', /^\/price-rules\/showtime-options$/, () => db.showtimes
    .map((s) => ({
      MaSuatChieu: s.MaSuatChieu, GioBatDau: s.GioBatDau, DinhDangChieu: s.DinhDangChieu, TrangThai: s.TrangThai,
      TenPhim: db.movies.find((m) => m.MaPhim === s.MaPhim)?.TenPhim ?? `Phim #${s.MaPhim}`
    }))
    .sort((a, b) => a.GioBatDau.localeCompare(b.GioBatDau))],
  ['get', /^\/price-rules\/lookup$/, (_, p) => {
    if (!toInt(p.showtimeId) || !toInt(p.seatTypeId) || !toInt(p.ticketTypeId)) {
      fail('Vui lòng chọn suất chiếu, loại ghế và loại vé hợp lệ');
    }
    return { Gia: fnGiaVeApDung(toInt(p.showtimeId), toInt(p.seatTypeId), toInt(p.ticketTypeId)) };
  }],
  ['post', /^\/price-rules$/, (_, __, body) => savePriceRule(body)],
  ['put', /^\/price-rules\/(\d+)$/, ([, id], __, body) => savePriceRule(body, Number(id))],
  ['delete', /^\/price-rules\/(\d+)$/, ([, id]) => deletePriceRule(Number(id))]
];

/** Adapter cho axios: trả kết quả giả lập sau ~250ms để giống gọi mạng */
export async function mockAdapter(config) {
  await new Promise((resolve) => setTimeout(resolve, 250));
  const method = config.method.toLowerCase();
  const url = config.url.replace(/^\/api/, '').split('?')[0];
  const body = typeof config.data === 'string' ? JSON.parse(config.data || '{}') : (config.data ?? {});
  const respond = (status, data) => ({ data, status, statusText: String(status), headers: {}, config, request: {} });
  for (const [m, pattern, handler] of routes) {
    const match = method === m && url.match(pattern);
    if (!match) continue;
    try {
      return respond(method === 'post' ? 201 : 200, handler(match, config.params ?? {}, body));
    } catch (err) {
      const status = err.status ?? 500;
      const error = new Error(err.message);
      error.response = respond(status, { message: err.message, sqlCode: 1644, ...(err.details || {}) });
      throw error;
    }
  }
  const error = new Error('Mock chưa hỗ trợ ' + method.toUpperCase() + ' ' + url);
  error.response = respond(404, { message: error.message });
  throw error;
}

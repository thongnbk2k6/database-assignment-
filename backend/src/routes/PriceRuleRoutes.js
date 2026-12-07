import { Router } from 'express';
import { PriceRuleRepository } from '../repositories/PriceRuleRepository.js';
import { asyncHandler } from '../utils/AsyncHandler.js';

const router = Router();

const DATETIME_RE = /^\d{4}-\d{2}-\d{2}( \d{2}:\d{2}(:\d{2})?)?$/;

/** Số nguyên dương từ query/body; rỗng -> null, sai -> NaN để route báo lỗi */
const toId = (value) => {
  if (value === undefined || value === null || value === '') return null;
  const n = Number(value);
  return Number.isInteger(n) && n > 0 ? n : NaN;
};

/** Số từ body; rỗng/không phải số -> null để NOT NULL/CHECK của bảng tự báo lỗi */
const toNumberOrNull = (value) => {
  if (value === undefined || value === null || value === '') return null;
  const n = Number(value);
  return Number.isFinite(n) ? n : null;
};

/**
 * Chuẩn hóa body thêm/sửa. Chỉ chặn dữ liệu sai kiểu; điều kiện nghiệp vụ
 * (khoảng hiệu lực, giá > 0, định dạng/khung giờ, FK, RB15) để CSDL kiểm tra.
 * @returns {{data?: object, error?: string}}
 */
function parseBody(body) {
  const { DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe } = body;
  for (const [label, value] of [['Hiệu lực từ', HieuLucTu], ['Hiệu lực đến', HieuLucDen]]) {
    if (value && !DATETIME_RE.test(value)) {
      return { error: `${label} phải có định dạng YYYY-MM-DD HH:mm:ss` };
    }
  }
  const seat = toId(MaLoaiGhe);
  const ticket = toId(MaLoaiVe);
  if (Number.isNaN(seat)) return { error: 'Mã loại ghế không hợp lệ' };
  if (Number.isNaN(ticket)) return { error: 'Mã loại vé không hợp lệ' };
  return {
    data: {
      DinhDangChieu: DinhDangChieu || null,
      KhungGio: KhungGio || null,
      HieuLucTu: HieuLucTu || null,
      HieuLucDen: HieuLucDen || null,
      MucGia: toNumberOrNull(MucGia),
      MaLoaiGhe: seat,
      MaLoaiVe: ticket
    }
  };
}

/**
 * Trigger RB15 chỉ báo "bị chồng lấn"; tìm thêm các quy tắc xung đột để
 * giao diện chỉ rõ quy tắc nào. Lỗi khác ném tiếp cho middleware chung.
 */
async function withOverlapDetails(err, data, excludeId) {
  if (err.errno === 1644 && String(err.sqlMessage).startsWith('RB15')) {
    err.details = { conflicts: await PriceRuleRepository.findOverlaps(data, excludeId) };
  }
  throw err;
}

const parseRuleId = (req, res) => {
  const id = toId(req.params.id);
  if (!id) {
    res.status(400).json({ message: 'Mã quy tắc giá không hợp lệ' });
    return null;
  }
  return id;
};

// GET /api/price-rules?format&timeSlot&seatTypeId&ticketTypeId&activeAt
router.get(
  '/',
  asyncHandler(async (req, res) => {
    const { format, timeSlot, activeAt } = req.query;
    const seatTypeId = toId(req.query.seatTypeId);
    const ticketTypeId = toId(req.query.ticketTypeId);
    if (Number.isNaN(seatTypeId) || Number.isNaN(ticketTypeId)) {
      return res.status(400).json({ message: 'Mã loại ghế / loại vé phải là số nguyên dương' });
    }
    if (activeAt && !DATETIME_RE.test(activeAt)) {
      return res.status(400).json({ message: 'Mốc hiệu lực phải có định dạng YYYY-MM-DD HH:mm:ss' });
    }
    const rules = await PriceRuleRepository.getPriceRules({
      format: format || null,
      timeSlot: timeSlot || null,
      seatTypeId,
      ticketTypeId,
      activeAt: activeAt || null
    });
    res.json(rules);
  })
);

// GET /api/price-rules/showtime-options (dropdown chọn suất khi tra giá)
router.get(
  '/showtime-options',
  asyncHandler(async (req, res) => {
    res.json(await PriceRuleRepository.getShowtimeOptions());
  })
);

// GET /api/price-rules/lookup?showtimeId&seatTypeId&ticketTypeId -> fn_GiaVeApDung
router.get(
  '/lookup',
  asyncHandler(async (req, res) => {
    const showtimeId = toId(req.query.showtimeId);
    const seatTypeId = toId(req.query.seatTypeId);
    const ticketTypeId = toId(req.query.ticketTypeId);
    if (!showtimeId || !seatTypeId || !ticketTypeId) {
      return res.status(400).json({ message: 'Vui lòng chọn suất chiếu, loại ghế và loại vé hợp lệ' });
    }
    const Gia = await PriceRuleRepository.lookupPrice(showtimeId, seatTypeId, ticketTypeId);
    res.json({ Gia });
  })
);

// POST /api/price-rules
router.post(
  '/',
  asyncHandler(async (req, res) => {
    const { data, error } = parseBody(req.body);
    if (error) return res.status(400).json({ message: error });
    const result = await PriceRuleRepository.createPriceRule(data).catch((err) =>
      withOverlapDetails(err, data, null)
    );
    res.status(201).json(result);
  })
);

// PUT /api/price-rules/:id
router.put(
  '/:id',
  asyncHandler(async (req, res) => {
    const id = parseRuleId(req, res);
    if (!id) return;
    if (!(await PriceRuleRepository.getPriceRuleById(id))) {
      return res.status(404).json({ message: 'Không tìm thấy quy tắc giá' });
    }
    const { data, error } = parseBody(req.body);
    if (error) return res.status(400).json({ message: error });
    const result = await PriceRuleRepository.updatePriceRule(id, data).catch((err) =>
      withOverlapDetails(err, data, id)
    );
    res.json(result);
  })
);

// DELETE /api/price-rules/:id
router.delete(
  '/:id',
  asyncHandler(async (req, res) => {
    const id = parseRuleId(req, res);
    if (!id) return;
    const deleted = await PriceRuleRepository.deletePriceRule(id);
    if (!deleted) {
      return res.status(404).json({ message: 'Không tìm thấy quy tắc giá' });
    }
    res.json({ MaQuyTac: id });
  })
);

export default router;

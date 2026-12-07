import pool from '../Database.js';

const SELECT_RULE = `
  SELECT pr.MaQuyTac,
         pr.DinhDangChieu,
         pr.KhungGio,
         pr.HieuLucTu,
         pr.HieuLucDen,
         pr.MucGia,
         pr.MaLoaiGhe,
         st.TenLoaiGhe,
         pr.MaLoaiVe,
         tt.TenLoaiVe
    FROM PRICE_RULE pr
    JOIN SEAT_TYPE st   ON st.MaLoaiGhe = pr.MaLoaiGhe
    JOIN TICKET_TYPE tt ON tt.MaLoaiVe  = pr.MaLoaiVe
`;

const ORDER_RULE = `
  ORDER BY FIELD(pr.DinhDangChieu, '2D', '3D', 'IMAX', '4DX'),
           FIELD(pr.KhungGio, 'SANG', 'CHIEU', 'TOI'),
           pr.MaLoaiGhe, pr.MaLoaiVe, pr.HieuLucTu
`;

/** MucGia là DECIMAL nên mysql2 trả về chuỗi: đổi sang số cho frontend */
const normalize = (row) => ({ ...row, MucGia: Number(row.MucGia) });

/**
 * Repository quản lý bảng PRICE_RULE.
 * Thêm/sửa dùng INSERT/UPDATE trực tiếp để trigger RB15
 * (trg_PriceRule_BeforeInsert_Overlap / trg_PriceRule_BeforeUpdate_Overlap)
 * và các CHECK của bảng tự kiểm tra dữ liệu.
 */
export class PriceRuleRepository {
  /**
   * Danh sách quy tắc giá, lọc tùy chọn theo điều kiện áp dụng
   * @param {{format?: string, timeSlot?: string, seatTypeId?: number, ticketTypeId?: number, activeAt?: string}} filters
   * @returns {Promise<Array>}
   */
  static async getPriceRules(filters = {}) {
    const where = [];
    const params = [];
    if (filters.format) {
      where.push('pr.DinhDangChieu = ?');
      params.push(filters.format);
    }
    if (filters.timeSlot) {
      where.push('pr.KhungGio = ?');
      params.push(filters.timeSlot);
    }
    if (filters.seatTypeId) {
      where.push('pr.MaLoaiGhe = ?');
      params.push(filters.seatTypeId);
    }
    if (filters.ticketTypeId) {
      where.push('pr.MaLoaiVe = ?');
      params.push(filters.ticketTypeId);
    }
    if (filters.activeAt) {
      // Hiệu lực nửa mở [HieuLucTu, HieuLucDen), cùng quy ước với fn_GiaVeApDung
      where.push('pr.HieuLucTu <= ? AND ? < pr.HieuLucDen');
      params.push(filters.activeAt, filters.activeAt);
    }

    const sql = SELECT_RULE + (where.length ? ` WHERE ${where.join(' AND ')}` : '') + ORDER_RULE;
    const [rows] = await pool.query(sql, params);
    return rows.map(normalize);
  }

  /**
   * @param {number} id Mã quy tắc
   * @returns {Promise<object|null>}
   */
  static async getPriceRuleById(id) {
    const [rows] = await pool.query(`${SELECT_RULE} WHERE pr.MaQuyTac = ?`, [id]);
    return rows[0] ? normalize(rows[0]) : null;
  }

  /**
   * Các quy tắc cùng 4 điều kiện có khoảng hiệu lực giao với khoảng đã cho.
   * Chỉ dùng để giải thích lỗi RB15 cho người dùng sau khi trigger đã từ chối.
   * @param {object} rule Quy tắc vừa bị từ chối
   * @param {number|null} excludeId Mã quy tắc đang sửa (không so với chính nó)
   * @returns {Promise<Array>}
   */
  static async findOverlaps(rule, excludeId = null) {
    const [rows] = await pool.query(
      `${SELECT_RULE}
        WHERE pr.MaLoaiVe = ? AND pr.MaLoaiGhe = ?
          AND pr.DinhDangChieu = ? AND pr.KhungGio = ?
          AND pr.HieuLucTu < ? AND pr.HieuLucDen > ?
          AND (? IS NULL OR pr.MaQuyTac <> ?)
        ORDER BY pr.HieuLucTu`,
      [
        rule.MaLoaiVe,
        rule.MaLoaiGhe,
        rule.DinhDangChieu,
        rule.KhungGio,
        rule.HieuLucDen,
        rule.HieuLucTu,
        excludeId,
        excludeId
      ]
    );
    return rows.map(normalize);
  }

  /**
   * @param {object} data Dữ liệu quy tắc giá
   * @returns {Promise<{MaQuyTac: number}>}
   */
  static async createPriceRule(data) {
    const [result] = await pool.query(
      `INSERT INTO PRICE_RULE (DinhDangChieu, KhungGio, HieuLucTu, HieuLucDen, MucGia, MaLoaiGhe, MaLoaiVe)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [
        data.DinhDangChieu,
        data.KhungGio,
        data.HieuLucTu,
        data.HieuLucDen,
        data.MucGia,
        data.MaLoaiGhe,
        data.MaLoaiVe
      ]
    );
    return { MaQuyTac: result.insertId };
  }

  /**
   * @param {number} id Mã quy tắc
   * @param {object} data Dữ liệu quy tắc giá
   * @returns {Promise<{MaQuyTac: number}>}
   */
  static async updatePriceRule(id, data) {
    await pool.query(
      `UPDATE PRICE_RULE
          SET DinhDangChieu = ?, KhungGio = ?, HieuLucTu = ?, HieuLucDen = ?,
              MucGia = ?, MaLoaiGhe = ?, MaLoaiVe = ?
        WHERE MaQuyTac = ?`,
      [
        data.DinhDangChieu,
        data.KhungGio,
        data.HieuLucTu,
        data.HieuLucDen,
        data.MucGia,
        data.MaLoaiGhe,
        data.MaLoaiVe,
        id
      ]
    );
    return { MaQuyTac: id };
  }

  /**
   * Vé đã bán lưu DonGia riêng nên xóa quy tắc không ảnh hưởng lịch sử giao dịch.
   * @param {number} id Mã quy tắc
   * @returns {Promise<number>} Số dòng đã xóa
   */
  static async deletePriceRule(id) {
    const [result] = await pool.query('DELETE FROM PRICE_RULE WHERE MaQuyTac = ?', [id]);
    return result.affectedRows;
  }

  /**
   * Danh sách mọi suất chiếu (kể cả đã chiếu/hủy) để chọn khi tra giá
   * @returns {Promise<Array>}
   */
  static async getShowtimeOptions() {
    const [rows] = await pool.query(
      `SELECT st.MaSuatChieu, st.GioBatDau, st.DinhDangChieu, st.TrangThai, m.TenPhim
         FROM SHOWTIME st
         JOIN MOVIE m ON m.MaPhim = st.MaPhim
        ORDER BY st.GioBatDau`
    );
    return rows;
  }

  /**
   * Tra giá áp dụng qua fn_GiaVeApDung
   * @returns {Promise<number>}
   */
  static async lookupPrice(showtimeId, seatTypeId, ticketTypeId) {
    const [rows] = await pool.query('SELECT fn_GiaVeApDung(?, ?, ?) AS Gia', [
      showtimeId,
      seatTypeId,
      ticketTypeId
    ]);
    return Number(rows[0].Gia);
  }
}

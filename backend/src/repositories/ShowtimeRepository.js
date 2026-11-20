import pool from '../Database.js';

/**
 * Repository tra cứu suất chiếu và chi tiết giá vé
 */
export class ShowtimeRepository {
  /**
   * Lấy danh sách suất chiếu mở bán theo rạp và ngày
   * @param {number} cinemaId Mã rạp
   * @param {string} date Ngày chiếu (YYYY-MM-DD)
   * @returns {Promise<Array>}
   */
  static async getShowtimesByCinemaAndDate(cinemaId, date) {
    const query = `
      SELECT st.MaSuatChieu,
             st.GioBatDau,
             st.DinhDangChieu,
             st.TrangThai,
             st.MaPhim,
             st.MaRap,
             st.SoPhong,
             c.Ten AS TenRap,
             sr.LoaiPhong
        FROM SHOWTIME st
        JOIN CINEMA c ON c.MaRap = st.MaRap
        JOIN SCREENING_ROOM sr ON sr.MaRap = st.MaRap AND sr.SoPhong = st.SoPhong
       WHERE st.TrangThai = 'MO_BAN'
         AND st.MaRap = ?
         AND DATE(st.GioBatDau) = ?
       ORDER BY st.GioBatDau ASC
    `;
    const [rows] = await pool.query(query, [cinemaId, date]);
    return rows;
  }

  /**
   * Lấy chi tiết suất chiếu, đếm ghế và bảng ma trận giá vé (fn_GiaVeApDung)
   * @param {number} id Mã suất chiếu
   * @param {string} at Mốc thời gian xét hiệu lực
   * @returns {Promise<object|null>}
   */
  static async getShowtimeDetail(id, at) {
    const showtimeQuery = `
      SELECT st.MaSuatChieu,
             st.GioBatDau,
             st.DinhDangChieu,
             st.TrangThai,
             st.MaPhim,
             m.TenPhim,
             m.ThoiLuong,
             m.GioiHanDoTuoi,
             m.Poster,
             st.MaRap,
             c.Ten AS TenRap,
             st.SoPhong,
             sr.LoaiPhong,
             sr.SucChua
        FROM SHOWTIME st
        JOIN MOVIE m ON m.MaPhim = st.MaPhim
        JOIN CINEMA c ON c.MaRap = st.MaRap
        JOIN SCREENING_ROOM sr ON sr.MaRap = st.MaRap AND sr.SoPhong = st.SoPhong
       WHERE st.MaSuatChieu = ?
    `;
    const [stRows] = await pool.query(showtimeQuery, [id]);
    if (!stRows || stRows.length === 0) {
      return null;
    }
    const showtime = stRows[0];

    // Đếm ghế theo 3 trạng thái
    const seatCountQuery = `
      SELECT
        SUM(CASE WHEN TrangThaiGhe = 'TRONG' THEN 1 ELSE 0 END) AS SoGheTrong,
        SUM(CASE WHEN TrangThaiGhe = 'DANG_GIU' AND (ThoiDiemHetHanGiu IS NULL OR ThoiDiemHetHanGiu > ?) THEN 1 ELSE 0 END) AS SoGheDangGiu,
        SUM(CASE WHEN TrangThaiGhe = 'DA_DAT' THEN 1 ELSE 0 END) AS SoGheDaBan
      FROM SHOWTIME_SEAT
      WHERE MaSuatChieu = ?
    `;
    const [seatRows] = await pool.query(seatCountQuery, [at, id]);
    const seatCounts = seatRows[0] || { SoGheTrong: 0, SoGheDangGiu: 0, SoGheDaBan: 0 };

    // Lấy toàn bộ SEAT_TYPE và TICKET_TYPE
    const [seatTypes] = await pool.query('SELECT MaLoaiGhe, TenLoaiGhe FROM SEAT_TYPE ORDER BY MaLoaiGhe');
    const [ticketTypes] = await pool.query('SELECT MaLoaiVe, TenLoaiVe FROM TICKET_TYPE ORDER BY MaLoaiVe');

    // Gọi hàm fn_GiaVeApDung cho từng cặp (MaLoaiGhe, MaLoaiVe)
    const priceMatrix = [];
    for (const st of seatTypes) {
      for (const tt of ticketTypes) {
        try {
          const [priceRows] = await pool.query(
            'SELECT fn_GiaVeApDung(?, ?, ?) AS Gia',
            [id, st.MaLoaiGhe, tt.MaLoaiVe]
          );
          const rawPrice = priceRows[0]?.Gia;
          priceMatrix.push({
            MaLoaiGhe: st.MaLoaiGhe,
            TenLoaiGhe: st.TenLoaiGhe,
            MaLoaiVe: tt.MaLoaiVe,
            TenLoaiVe: tt.TenLoaiVe,
            Gia: rawPrice !== null ? Number(rawPrice) : null,
            Loi: null
          });
        } catch (err) {
          priceMatrix.push({
            MaLoaiGhe: st.MaLoaiGhe,
            TenLoaiGhe: st.TenLoaiGhe,
            MaLoaiVe: tt.MaLoaiVe,
            TenLoaiVe: tt.TenLoaiVe,
            Gia: null,
            Loi: err.sqlMessage || err.message
          });
        }
      }
    }

    return {
      ...showtime,
      SoGheTrong: Number(seatCounts.SoGheTrong || 0),
      SoGheDangGiu: Number(seatCounts.SoGheDangGiu || 0),
      SoGheDaBan: Number(seatCounts.SoGheDaBan || 0),
      BangGia: priceMatrix,
      DanhSachLoaiGhe: seatTypes,
      DanhSachLoaiVe: ticketTypes
    };
  }
}

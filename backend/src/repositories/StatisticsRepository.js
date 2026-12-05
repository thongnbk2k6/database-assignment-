import pool from '../Database.js';

/**
 * Repository thống kê hiệu suất suất chiếu
 */
export class StatisticsRepository {
  /**
   * Thống kê tỷ lệ lấp đầy ghế qua thủ tục sp_ThongKeLapDayGhe
   * @param {number|null} month Tháng
   * @param {number|null} year Năm
   * @param {number|null} movieId Mã phim
   * @param {number|null} minRate Tỷ lệ lấp đầy tối thiểu (%)
   * @param {string|null} at Mốc thời gian xét ghế giữ
   * @returns {Promise<Array>}
   */
  static async getOccupancyStatistics(month, year, movieId, minRate, at) {
    const [result] = await pool.query(
      'CALL sp_ThongKeLapDayGhe(?, ?, ?, ?, ?)',
      [
        month !== undefined && month !== null && month !== '' ? Number(month) : null,
        year !== undefined && year !== null && year !== '' ? Number(year) : null,
        movieId !== undefined && movieId !== null && movieId !== '' ? Number(movieId) : null,
        minRate !== undefined && minRate !== null && minRate !== '' ? Number(minRate) : null,
        at || null
      ]
    );
    return result[0] || [];
  }
}

import pool from '../Database.js';

/**
 * Repository tra cứu danh mục dùng chung (thể loại, rạp)
 */
export class LookupRepository {
  /**
   * Lấy danh sách thể loại phim
   * @returns {Promise<Array<{MaTheLoai: number, TenTheLoai: string}>>}
   */
  static async getGenres() {
    const [rows] = await pool.query(
      'SELECT MaTheLoai, TenTheLoai FROM GENRE ORDER BY TenTheLoai'
    );
    return rows;
  }

  /**
   * Lấy danh sách cụm rạp
   * @returns {Promise<Array<{MaRap: number, Ten: string}>>}
   */
  static async getCinemas() {
    const [rows] = await pool.query(
      'SELECT MaRap, Ten FROM CINEMA ORDER BY MaRap'
    );
    return rows;
  }

  /**
   * Lấy danh sách loại ghế
   * @returns {Promise<Array<{MaLoaiGhe: number, TenLoaiGhe: string}>>}
   */
  static async getSeatTypes() {
    const [rows] = await pool.query(
      'SELECT MaLoaiGhe, TenLoaiGhe FROM SEAT_TYPE ORDER BY MaLoaiGhe'
    );
    return rows;
  }

  /**
   * Lấy danh sách loại vé
   * @returns {Promise<Array<{MaLoaiVe: number, TenLoaiVe: string}>>}
   */
  static async getTicketTypes() {
    const [rows] = await pool.query(
      'SELECT MaLoaiVe, TenLoaiVe FROM TICKET_TYPE ORDER BY MaLoaiVe'
    );
    return rows;
  }
}

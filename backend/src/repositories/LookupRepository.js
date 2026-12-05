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
}

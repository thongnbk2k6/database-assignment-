import pool from '../Database.js';

/**
 * Repository xử lý các nghiệp vụ quản lý phim
 */
export class MovieRepository {
  /**
   * Lấy danh sách phim rút gọn phục vụ chọn trong dropdown
   * @returns {Promise<Array<{MaPhim: number, TenPhim: string}>>}
   */
  static async getMovieOptions() {
    const [rows] = await pool.query(
      'SELECT MaPhim, TenPhim FROM MOVIE ORDER BY TenPhim'
    );
    return rows;
  }

  /**
   * Tìm kiếm phim qua thủ tục sp_SearchMovies
   * @param {string|null} keyword
   * @param {number|null} genreId
   * @param {number|null} cinemaId
   * @param {string|null} date
   * @returns {Promise<Array>}
   */
  static async searchMovies(keyword, genreId, cinemaId, date) {
    const [result] = await pool.query(
      'CALL sp_SearchMovies(?, ?, ?, ?)',
      [keyword || null, genreId || null, cinemaId || null, date || null]
    );
    return result[0] || [];
  }

  /**
   * Lấy chi tiết thông tin phim kèm danh sách thể loại và diễn viên
   * @param {number} id Mã phim
   * @returns {Promise<object|null>}
   */
  static async getMovieById(id) {
    const [movies] = await pool.query(
      'SELECT * FROM MOVIE WHERE MaPhim = ?',
      [id]
    );
    if (!movies || movies.length === 0) {
      return null;
    }
    const movie = movies[0];

    const [genres] = await pool.query(
      'SELECT MaTheLoai FROM MOVIE_GENRE WHERE MaPhim = ?',
      [id]
    );
    movie.DsTheLoai = genres.map((g) => g.MaTheLoai);

    const [actors] = await pool.query(
      'SELECT TenDienVien FROM MOVIE_ACTOR WHERE MaPhim = ?',
      [id]
    );
    movie.DsDienVien = actors.map((a) => a.TenDienVien);

    return movie;
  }

  /**
   * Thêm phim mới thông qua thủ tục sp_ThemPhim
   * @param {object} data Dữ liệu phim
   * @returns {Promise<{MaPhim: number}>}
   */
  static async createMovie(data) {
    const connection = await pool.getConnection();
    try {
      const {
        TenPhim,
        ThoiLuong,
        NgayKhoiChieu,
        NgonNgu,
        NoiDungTomTat,
        Trailer,
        Poster,
        GioiHanDoTuoi,
        TrangThaiChieu,
        DaoDien,
        DsTheLoai,
        DsDienVien
      } = data;

      await connection.query(
        'CALL sp_ThemPhim(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, @ma)',
        [
          TenPhim,
          ThoiLuong,
          NgayKhoiChieu,
          NgonNgu,
          NoiDungTomTat || null,
          Trailer || null,
          Poster || null,
          GioiHanDoTuoi || 'P',
          TrangThaiChieu || 'SAP_CHIEU',
          DaoDien || null,
          JSON.stringify(DsTheLoai || []),
          JSON.stringify(DsDienVien || [])
        ]
      );

      const [outRows] = await connection.query('SELECT @ma AS MaPhim');
      const maPhim = outRows[0]?.MaPhim;
      return { MaPhim: maPhim };
    } finally {
      connection.release();
    }
  }

  /**
   * Cập nhật phim thông qua thủ tục sp_SuaPhim
   * @param {number} id Mã phim
   * @param {object} data Dữ liệu phim
   * @returns {Promise<{MaPhim: number}>}
   */
  static async updateMovie(id, data) {
    const {
      TenPhim,
      ThoiLuong,
      NgayKhoiChieu,
      NgonNgu,
      NoiDungTomTat,
      Trailer,
      Poster,
      GioiHanDoTuoi,
      TrangThaiChieu,
      DaoDien,
      DsTheLoai,
      DsDienVien
    } = data;

    await pool.query(
      'CALL sp_SuaPhim(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        id,
        TenPhim,
        ThoiLuong,
        NgayKhoiChieu,
        NgonNgu,
        NoiDungTomTat || null,
        Trailer || null,
        Poster || null,
        GioiHanDoTuoi || null,
        TrangThaiChieu || null,
        DaoDien || null,
        DsTheLoai ? JSON.stringify(DsTheLoai) : null,
        DsDienVien ? JSON.stringify(DsDienVien) : null
      ]
    );

    return { MaPhim: id };
  }

  /**
   * Xóa phim thông qua thủ tục sp_XoaPhim
   * @param {number} id Mã phim
   * @returns {Promise<{MaPhim: number}>}
   */
  static async deleteMovie(id) {
    await pool.query('CALL sp_XoaPhim(?)', [id]);
    return { MaPhim: id };
  }
}

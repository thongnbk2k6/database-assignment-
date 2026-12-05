import { Router } from 'express';
import { MovieRepository } from '../repositories/MovieRepository.js';
import { asyncHandler } from '../utils/AsyncHandler.js';

const router = Router();

/** Chuyển giá trị số từ body; rỗng/không phải số -> null để thủ tục SQL tự báo lỗi cụ thể */
const toIntOrNull = (value) => {
  if (value === undefined || value === null || value === '') return null;
  const n = Number(value);
  return Number.isFinite(n) ? n : null;
};

// GET /api/movies/options (dùng cho dropdown chọn phim ở màn 3)
router.get(
  '/options',
  asyncHandler(async (req, res) => {
    const options = await MovieRepository.getMovieOptions();
    res.json(options);
  })
);

// GET /api/movies?keyword&genreId&cinemaId&date
router.get(
  '/',
  asyncHandler(async (req, res) => {
    const { keyword, genreId, cinemaId, date } = req.query;

    const parsedGenreId = genreId ? Number(genreId) : null;
    const parsedCinemaId = cinemaId ? Number(cinemaId) : null;

    if (genreId && (!Number.isInteger(parsedGenreId) || parsedGenreId <= 0)) {
      return res.status(400).json({ message: 'Mã thể loại phải là số nguyên dương' });
    }
    if (cinemaId && (!Number.isInteger(parsedCinemaId) || parsedCinemaId <= 0)) {
      return res.status(400).json({ message: 'Mã rạp phải là số nguyên dương' });
    }
    if (date && !/^\d{4}-\d{2}-\d{2}$/.test(date)) {
      return res.status(400).json({ message: 'Ngày chiếu phải có định dạng YYYY-MM-DD' });
    }

    const movies = await MovieRepository.searchMovies(
      keyword?.trim() || null,
      parsedGenreId,
      parsedCinemaId,
      date || null
    );
    res.json(movies);
  })
);

// GET /api/movies/:id
router.get(
  '/:id',
  asyncHandler(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      return res.status(400).json({ message: 'Mã phim không hợp lệ' });
    }

    const movie = await MovieRepository.getMovieById(id);
    if (!movie) {
      return res.status(404).json({ message: 'Không tìm thấy phim' });
    }
    res.json(movie);
  })
);

// POST /api/movies
router.post(
  '/',
  asyncHandler(async (req, res) => {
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
    } = req.body;

    const result = await MovieRepository.createMovie({
      TenPhim: TenPhim?.trim(),
      ThoiLuong: toIntOrNull(ThoiLuong),
      NgayKhoiChieu,
      NgonNgu: NgonNgu?.trim(),
      NoiDungTomTat: NoiDungTomTat?.trim() || null,
      Trailer: Trailer?.trim() || null,
      Poster: Poster?.trim() || null,
      GioiHanDoTuoi: GioiHanDoTuoi || 'P',
      TrangThaiChieu: TrangThaiChieu || 'SAP_CHIEU',
      DaoDien: DaoDien?.trim() || null,
      DsTheLoai: Array.isArray(DsTheLoai) ? DsTheLoai : [],
      DsDienVien: Array.isArray(DsDienVien) ? DsDienVien : []
    });

    res.status(201).json(result);
  })
);

// PUT /api/movies/:id
router.put(
  '/:id',
  asyncHandler(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      return res.status(400).json({ message: 'Mã phim không hợp lệ' });
    }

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
    } = req.body;

    const result = await MovieRepository.updateMovie(id, {
      TenPhim: TenPhim?.trim(),
      ThoiLuong: toIntOrNull(ThoiLuong),
      NgayKhoiChieu,
      NgonNgu: NgonNgu?.trim(),
      NoiDungTomTat: NoiDungTomTat?.trim() || null,
      Trailer: Trailer?.trim() || null,
      Poster: Poster?.trim() || null,
      GioiHanDoTuoi: GioiHanDoTuoi || null,
      TrangThaiChieu: TrangThaiChieu || null,
      DaoDien: DaoDien?.trim() || null,
      DsTheLoai: Array.isArray(DsTheLoai) ? DsTheLoai : null,
      DsDienVien: Array.isArray(DsDienVien) ? DsDienVien : null
    });

    res.json(result);
  })
);

// DELETE /api/movies/:id
router.delete(
  '/:id',
  asyncHandler(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      return res.status(400).json({ message: 'Mã phim không hợp lệ' });
    }

    const result = await MovieRepository.deleteMovie(id);
    res.json(result);
  })
);

export default router;

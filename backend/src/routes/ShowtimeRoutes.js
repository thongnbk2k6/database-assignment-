import { Router } from 'express';
import { ShowtimeRepository } from '../repositories/ShowtimeRepository.js';
import { asyncHandler } from '../utils/AsyncHandler.js';

const router = Router();

// GET /api/showtimes?cinemaId&date
router.get(
  '/',
  asyncHandler(async (req, res) => {
    const { cinemaId, date } = req.query;

    const parsedCinemaId = cinemaId ? Number(cinemaId) : null;
    if (!cinemaId || !Number.isInteger(parsedCinemaId) || parsedCinemaId <= 0) {
      return res.status(400).json({ message: 'Vui lòng chọn rạp hợp lệ' });
    }
    if (!date || !/^\d{4}-\d{2}-\d{2}$/.test(date)) {
      return res.status(400).json({ message: 'Ngày chiếu phải có định dạng YYYY-MM-DD' });
    }

    const showtimes = await ShowtimeRepository.getShowtimesByCinemaAndDate(
      parsedCinemaId,
      date
    );
    res.json(showtimes);
  })
);

// GET /api/showtimes/:id/detail?at=
router.get(
  '/:id/detail',
  asyncHandler(async (req, res) => {
    const id = Number(req.params.id);
    if (!Number.isInteger(id) || id <= 0) {
      return res.status(400).json({ message: 'Mã suất chiếu không hợp lệ' });
    }

    // Mốc mặc định theo giờ máy chủ (không dùng toISOString vì là giờ UTC)
    const now = new Date();
    const pad = (n) => String(n).padStart(2, '0');
    const at = req.query.at ||
      `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())} ${pad(now.getHours())}:${pad(now.getMinutes())}:${pad(now.getSeconds())}`;

    const detail = await ShowtimeRepository.getShowtimeDetail(id, at);
    if (!detail) {
      return res.status(404).json({ message: 'Không tìm thấy suất chiếu' });
    }
    res.json(detail);
  })
);

export default router;

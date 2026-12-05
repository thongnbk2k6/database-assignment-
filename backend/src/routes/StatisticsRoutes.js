import { Router } from 'express';
import { StatisticsRepository } from '../repositories/StatisticsRepository.js';
import { asyncHandler } from '../utils/AsyncHandler.js';

const router = Router();

// GET /api/statistics/occupancy?month&year&movieId&minRate&at
router.get(
  '/occupancy',
  asyncHandler(async (req, res) => {
    const { month, year, movieId, minRate, at } = req.query;

    const stats = await StatisticsRepository.getOccupancyStatistics(
      month,
      year,
      movieId,
      minRate,
      at
    );
    res.json(stats);
  })
);

export default router;

import { Router } from 'express';
import { LookupRepository } from '../repositories/LookupRepository.js';
import { asyncHandler } from '../utils/AsyncHandler.js';

const router = Router();

router.get(
  '/genres',
  asyncHandler(async (req, res) => {
    const genres = await LookupRepository.getGenres();
    res.json(genres);
  })
);

router.get(
  '/cinemas',
  asyncHandler(async (req, res) => {
    const cinemas = await LookupRepository.getCinemas();
    res.json(cinemas);
  })
);

export default router;

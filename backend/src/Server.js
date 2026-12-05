import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import pool from './Database.js';
import { mapSqlError } from './utils/SqlErrorMapper.js';
import lookupRoutes from './routes/LookupRoutes.js';
import movieRoutes from './routes/MovieRoutes.js';
import showtimeRoutes from './routes/ShowtimeRoutes.js';
import statisticsRoutes from './routes/StatisticsRoutes.js';

dotenv.config();

const app = express();
const port = process.env.PORT || 4000;

app.use(cors());
app.use(express.json());

// API kiểm tra trạng thái kết nối MySQL
app.get('/api/health', async (req, res, next) => {
  try {
    const [rows] = await pool.query('SELECT DATABASE() AS db, VERSION() AS version');
    res.json({
      status: 'UP',
      db: rows[0]?.db,
      version: rows[0]?.version
    });
  } catch (err) {
    next(err);
  }
});

// Đăng ký các routes nghiệp vụ
app.use('/api', lookupRoutes);
app.use('/api/movies', movieRoutes);
app.use('/api/showtimes', showtimeRoutes);
app.use('/api/statistics', statisticsRoutes);

// Middleware xử lý lỗi tập trung
app.use((err, req, res, next) => {
  const { status, message, sqlCode } = mapSqlError(err);
  res.status(status).json({ message, sqlCode });
});

app.listen(port, () => {
  console.log(`Backend server đang chạy tại http://localhost:${port}`);
});

export default app;

import mysql from 'mysql2/promise';
import dotenv from 'dotenv';

dotenv.config();

/**
 * Pool kết nối cơ sở dữ liệu MySQL
 */
const pool = mysql.createPool({
  host: process.env.DB_HOST || 'localhost',
  port: Number(process.env.DB_PORT) || 3306,
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASSWORD || 'root',
  database: process.env.DB_NAME || 'cgv_db',
  charset: 'utf8mb4',
  dateStrings: true,
  connectionLimit: 10,
  waitForConnections: true,
  queueLimit: 0
});

export default pool;

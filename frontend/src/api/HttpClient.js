import axios from 'axios';
import { mockAdapter } from '../mock/MockAdapter.js';

/** Mặc định dùng dữ liệu giả trong src/mock (không cần backend). Đặt VITE_USE_MOCK=false trong .env để gọi backend thật qua proxy /api */
export const USE_MOCK = import.meta.env.VITE_USE_MOCK !== 'false';

const HttpClient = axios.create({
  baseURL: '/api',
  ...(USE_MOCK ? { adapter: mockAdapter } : {}),
  timeout: 10000,
  headers: {
    'Content-Type': 'application/json'
  }
});

HttpClient.interceptors.response.use(
  (response) => response.data,
  (error) => {
    const message =
      error.response?.data?.message ||
      (error.code === 'ECONNREFUSED'
        ? 'Không thể kết nối đến máy chủ backend (Port 4000)'
        : 'Không kết nối được máy chủ');
    const err = new Error(message);
    // Giữ nguyên body lỗi để màn hình đọc thêm chi tiết (vd. conflicts của RB15)
    err.data = error.response?.data;
    return Promise.reject(err);
  }
);

export default HttpClient;

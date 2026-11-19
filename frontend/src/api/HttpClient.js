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
    return Promise.reject(new Error(message));
  }
);

export default HttpClient;

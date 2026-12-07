import dayjs from 'dayjs';

export const DEMO_NOW = dayjs(import.meta.env.VITE_DEMO_NOW || '2026-11-06T10:25:00');

export const AGE_OPTIONS = [
  { value: 'P', label: 'P – Phổ biến cho mọi độ tuổi' },
  { value: 'K', label: 'K – Dưới 13 tuổi xem cùng người lớn' },
  { value: 'T13', label: 'T13 – Từ 13 tuổi trở lên' },
  { value: 'T16', label: 'T16 – Từ 16 tuổi trở lên' },
  { value: 'T18', label: 'T18 – Từ 18 tuổi trở lên' }
];

export const STATUS_OPTIONS = [
  { value: 'SAP_CHIEU', label: 'Sắp chiếu', color: 'info' },
  { value: 'DANG_CHIEU', label: 'Đang chiếu', color: 'success' },
  { value: 'NGUNG_CHIEU', label: 'Ngừng chiếu', color: 'default' }
];

export const AGE_COLOR_MAP = {
  P: { bg: 'rgba(163, 163, 163, 0.16)', text: '#A3A3A3', border: '#5C5C5C' },
  K: { bg: 'rgba(163, 163, 163, 0.16)', text: '#A3A3A3', border: '#5C5C5C' },
  T13: { bg: 'rgba(250, 173, 20, 0.16)', text: '#FAAD14', border: '#FAAD14' },
  T16: { bg: 'rgba(231, 26, 15, 0.16)', text: '#E71A0F', border: '#E71A0F' },
  T18: { bg: 'rgba(231, 26, 15, 0.16)', text: '#FF4D4F', border: '#FF4D4F' }
};

export const STATUS_COLOR_MAP = {
  SAP_CHIEU: { bg: 'rgba(59, 130, 246, 0.16)', text: '#3B82F6', border: '#3B82F6' },
  DANG_CHIEU: { bg: 'rgba(82, 196, 26, 0.16)', text: '#52C41A', border: '#52C41A' },
  NGUNG_CHIEU: { bg: 'rgba(92, 92, 92, 0.16)', text: '#A3A3A3', border: '#5C5C5C' }
};

/** Định dạng chiếu hợp lệ của PRICE_RULE (CHECK chk_price_dd) */
export const FORMAT_OPTIONS = ['2D', '3D', 'IMAX', '4DX'].map((v) => ({ value: v, label: v }));

/** Khung giờ của PRICE_RULE (CHECK chk_price_khung); mốc giờ theo quy ước trong fn_GiaVeApDung */
export const TIME_SLOT_OPTIONS = [
  { value: 'SANG', label: 'Sáng', range: '00:00 – 12:00' },
  { value: 'CHIEU', label: 'Chiều', range: '12:00 – 18:00' },
  { value: 'TOI', label: 'Tối', range: '18:00 – 24:00' }
];

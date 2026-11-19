import dayjs from 'dayjs';

/** Định dạng DD/MM/YYYY, trả về '—' nếu rỗng. */
export function formatDate(date) {
  if (!date) return '—';
  return dayjs(date).format('DD/MM/YYYY');
}

/** Định dạng DD/MM HH:mm, trả về '—' nếu rỗng. */
export function formatDateTime(dateTime) {
  if (!dateTime) return '—';
  return dayjs(dateTime).format('DD/MM HH:mm');
}

/** Định dạng tiền tệ VND (vd: 180.000đ), trả về '—' nếu giá trị không hợp lệ. */
export function formatCurrency(amount) {
  if (amount === null || amount === undefined || isNaN(amount)) return '—';
  return new Intl.NumberFormat('vi-VN').format(Number(amount)) + 'đ';
}

/** Định dạng phần trăm chuẩn 2 chữ số thập phân (vd: 12,50%), trả về '—' nếu không hợp lệ. */
export function formatPercent(percent) {
  if (percent === null || percent === undefined || isNaN(percent)) return '—';
  return (
    new Intl.NumberFormat('vi-VN', {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2
    }).format(Number(percent)) + '%'
  );
}

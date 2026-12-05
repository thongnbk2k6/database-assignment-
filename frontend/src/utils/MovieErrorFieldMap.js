/** Ánh xạ thông báo lỗi nghiệp vụ từ SQL sang trường form Ant Design, trả về null nếu không khớp. */
export function mapMovieErrorMessageToField(message) {
  if (!message) return null;
  const lower = message.toLowerCase();

  if (lower.includes('tên phim') || lower.includes('trùng tên')) {
    return 'TenPhim';
  }
  if (lower.includes('thời lượng')) {
    return 'ThoiLuong';
  }
  if (lower.includes('thể loại')) {
    return 'DsTheLoai';
  }
  if (lower.includes('ngôn ngữ')) {
    return 'NgonNgu';
  }
  if (lower.includes('ngày khởi chiếu')) {
    return 'NgayKhoiChieu';
  }
  if (lower.includes('diễn viên')) {
    return 'DsDienVien';
  }
  if (lower.includes('độ tuổi')) {
    return 'GioiHanDoTuoi';
  }
  if (lower.includes('trạng thái')) {
    return 'TrangThaiChieu';
  }
  if (lower.includes('đạo diễn')) {
    return 'DaoDien';
  }

  return null;
}

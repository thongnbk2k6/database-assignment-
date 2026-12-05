/**
 * Ánh xạ mã lỗi MySQL sang mã HTTP status và thông báo tương ứng
 * @param {Error} err Lỗi phát sinh từ MySQL hoặc Express
 * @returns {{ status: number, message: string, sqlCode: string|number|null }}
 */
export function mapSqlError(err) {
  const errno = err.errno;
  const code = err.code;
  const sqlMessage = err.sqlMessage || err.message;

  // SIGNAL SQLSTATE '45000' từ Stored Procedure / Trigger / Function
  if (errno === 1644 || code === 'ER_SIGNAL_EXCEPTION') {
    return {
      status: 400,
      message: sqlMessage,
      sqlCode: errno || 1644
    };
  }

  // Lỗi trùng lặp khóa chính / UNIQUE (ER_DUP_ENTRY)
  if (errno === 1062) {
    return {
      status: 409,
      message: `Dữ liệu bị trùng: ${sqlMessage}`,
      sqlCode: errno
    };
  }

  // Cột NOT NULL bị thiếu hoặc vi phạm CHECK constraint (ER_BAD_NULL_ERROR, ER_CHECK_CONSTRAINT_VIOLATED)
  if (errno === 1048 || errno === 3819) {
    return {
      status: 400,
      message: `Dữ liệu không hợp lệ: ${sqlMessage}`,
      sqlCode: errno
    };
  }

  // Vi phạm ràng buộc khóa ngoại (ER_ROW_IS_REFERENCED_2, ER_NO_REFERENCED_ROW_2)
  if (errno === 1451 || errno === 1452) {
    return {
      status: 409,
      message: `Vi phạm ràng buộc khóa ngoại: ${sqlMessage}`,
      sqlCode: errno
    };
  }

  // Lỗi kết nối MySQL
  if (
    code === 'ECONNREFUSED' ||
    code === 'ER_ACCESS_DENIED_ERROR' ||
    code === 'ER_BAD_DB_ERROR'
  ) {
    return {
      status: 503,
      message: 'Không kết nối được MySQL (cgv_db). Kiểm tra Docker.',
      sqlCode: code
    };
  }

  // Lỗi máy chủ khác
  console.error('Lỗi chưa phân loại:', err);
  return {
    status: 500,
    message: err.message || 'Lỗi máy chủ',
    sqlCode: code || errno || null
  };
}

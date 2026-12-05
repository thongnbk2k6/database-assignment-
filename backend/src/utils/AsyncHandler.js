/**
 * Wrapper bắt lỗi async cho Express route handlers
 * @param {Function} fn Hàm xử lý route async
 * @returns {Function} Express middleware
 */
export const asyncHandler = (fn) => (req, res, next) => {
  Promise.resolve(fn(req, res, next)).catch(next);
};

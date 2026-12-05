import React, { useEffect, useState } from 'react';
import { Card, Button, Spin, Tooltip, Tag } from 'antd';
import { X, Clock, MapPin, AlertCircle } from 'lucide-react';
import dayjs from 'dayjs';
import { ShowtimeApi } from '../../api/ShowtimeApi.js';
import { formatCurrency } from '../../utils/Format.js';
import { DEMO_NOW } from '../../utils/Constants.js';
import { COLORS } from '../../Theme.js';

const WEEKDAYS = ['Chủ Nhật', 'Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy'];

export const ShowtimeDetailPanel = ({ showtimeId, onClose }) => {
  const [detail, setDetail] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState(null);

  useEffect(() => {
    if (!showtimeId) return;

    setLoading(true);
    setError(null);
    ShowtimeApi.getShowtimeDetail(
      showtimeId,
      DEMO_NOW.format('YYYY-MM-DD HH:mm:ss')
    )
      .then((data) => {
        setDetail(data);
      })
      .catch((err) => {
        setError(err.message || 'Lỗi tải chi tiết suất chiếu');
      })
      .finally(() => {
        setLoading(false);
      });
  }, [showtimeId]);

  if (!showtimeId) return null;

  const startTime = detail ? dayjs(detail.GioBatDau) : null;
  const dayName = startTime ? WEEKDAYS[startTime.day()] : '';

  return (
    <Card
      style={{
        width: '360px',
        minWidth: '360px',
        backgroundColor: COLORS.bgSurface,
        borderRadius: '10px',
        border: `2px solid ${COLORS.primary}`,
        position: 'sticky',
        top: '90px',
        height: 'fit-content'
      }}
      bodyStyle={{ padding: '20px' }}
    >
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '16px' }}>
        <div>
          <div style={{ fontSize: '12px', fontWeight: 600, color: COLORS.primary }}>
            SUẤT CHIẾU #{showtimeId}
          </div>
          <div style={{ fontSize: '16px', fontWeight: 700, color: COLORS.text, marginTop: '2px' }}>
            {detail?.TenPhim || 'Đang tải...'}
          </div>
        </div>
        <Button
          type="text"
          size="small"
          icon={<X size={18} color={COLORS.textSecondary} />}
          onClick={onClose}
        />
      </div>

      <Spin spinning={loading}>
        {error ? (
          <div style={{ color: COLORS.error, fontSize: '13px', padding: '16px 0' }}>
            <AlertCircle size={16} style={{ verticalAlign: 'middle', marginRight: 6 }} />
            {error}
          </div>
        ) : detail ? (
          <div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '8px' }}>
              <Clock size={15} color={COLORS.textSecondary} />
              <span style={{ fontSize: '13px', color: COLORS.text }}>
                {startTime.format('HH:mm')} · {dayName} {startTime.format('DD/MM/YYYY')} ·{' '}
                <strong style={{ color: COLORS.primary }}>{detail.DinhDangChieu}</strong>
              </span>
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '16px' }}>
              <MapPin size={15} color={COLORS.textSecondary} />
              <span style={{ fontSize: '13px', color: COLORS.textSecondary }}>
                {detail.TenRap} · Phòng {detail.SoPhong} ({detail.LoaiPhong})
              </span>
            </div>

            <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap', marginBottom: '20px' }}>
              <Tag color="success" style={{ margin: 0, padding: '2px 8px', fontSize: '12px' }}>
                {detail.SoGheTrong} ghế trống
              </Tag>
              <Tag color="warning" style={{ margin: 0, padding: '2px 8px', fontSize: '12px' }}>
                {detail.SoGheDangGiu} đang giữ
              </Tag>
              <Tag color="error" style={{ margin: 0, padding: '2px 8px', fontSize: '12px' }}>
                {detail.SoGheDaBan} đã bán
              </Tag>
            </div>

            <div style={{ marginBottom: '12px' }}>
              <div
                style={{
                  fontSize: '13px',
                  fontWeight: 600,
                  color: COLORS.text,
                  marginBottom: '10px'
                }}
              >
                Bảng giá vé áp dụng (fn_GiaVeApDung)
              </div>

              <table
                style={{
                  width: '100%',
                  borderCollapse: 'collapse',
                  fontSize: '12px',
                  backgroundColor: COLORS.bgElevated,
                  borderRadius: '6px',
                  overflow: 'hidden'
                }}
              >
                <thead>
                  <tr style={{ borderBottom: `1px solid ${COLORS.border}` }}>
                    <th style={{ padding: '8px 6px', textAlign: 'left', color: COLORS.textSecondary }}>
                      Loại ghế
                    </th>
                    {detail.DanhSachLoaiVe?.map((tv) => (
                      <th
                        key={tv.MaLoaiVe}
                        style={{ padding: '8px 4px', textAlign: 'right', color: COLORS.textSecondary }}
                      >
                        {tv.TenLoaiVe}
                      </th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {detail.DanhSachLoaiGhe?.map((tg) => (
                    <tr
                      key={tg.MaLoaiGhe}
                      style={{ borderBottom: `1px solid ${COLORS.border}` }}
                    >
                      <td style={{ padding: '8px 6px', fontWeight: 600, color: COLORS.text }}>
                        {tg.TenLoaiGhe}
                      </td>
                      {detail.DanhSachLoaiVe?.map((tv) => {
                        const cell = detail.BangGia?.find(
                          (p) => p.MaLoaiGhe === tg.MaLoaiGhe && p.MaLoaiVe === tv.MaLoaiVe
                        );

                        return (
                          <td
                            key={tv.MaLoaiVe}
                            style={{ padding: '8px 4px', textAlign: 'right' }}
                          >
                            {cell?.Gia !== null && cell?.Gia !== undefined ? (
                              <span style={{ fontWeight: 600, color: COLORS.text }}>
                                {formatCurrency(cell.Gia)}
                              </span>
                            ) : (
                              <Tooltip title={cell?.Loi || 'Chưa có quy tắc giá'}>
                                <span style={{ color: COLORS.textDisabled, cursor: 'help' }}>
                                  —
                                </span>
                              </Tooltip>
                            )}
                          </td>
                        );
                      })}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            <div style={{ fontSize: '11px', color: COLORS.textSecondary, fontStyle: 'italic', lineHeight: 1.4 }}>
              * Giá trước voucher và điểm thưởng. Ký hiệu “—”: chưa có quy tắc giá cho tổ hợp này.
            </div>
          </div>
        ) : null}
      </Spin>
    </Card>
  );
};

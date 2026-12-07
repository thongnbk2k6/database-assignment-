import React, { useEffect, useState } from 'react';
import { Card, Form, Select, Button } from 'antd';
import { Calculator, AlertCircle } from 'lucide-react';
import dayjs from 'dayjs';
import { PriceRuleApi } from '../../api/PriceRuleApi.js';
import { formatCurrency } from '../../utils/Format.js';
import { COLORS } from '../../Theme.js';

const STATUS_LABEL = { MO_BAN: 'mở bán', DA_CHIEU: 'đã chiếu', HUY: 'hủy' };

/** Khung giờ suy ra từ giờ bắt đầu suất, cùng mốc với fn_GiaVeApDung */
const timeSlotOf = (dateTime) => {
  const hour = dayjs(dateTime).hour();
  if (hour < 12) return 'Sáng';
  if (hour < 18) return 'Chiều';
  return 'Tối';
};

/** Tra giá áp dụng cho một suất chiếu qua fn_GiaVeApDung, để kiểm tra ngay quy tắc vừa thêm/sửa */
export const PriceLookupCard = ({ seatTypes = [], ticketTypes = [], refreshKey }) => {
  const [form] = Form.useForm();
  const [showtimes, setShowtimes] = useState([]);
  const [loading, setLoading] = useState(false);
  const [result, setResult] = useState(null);

  useEffect(() => {
    PriceRuleApi.getShowtimeOptions()
      .then(setShowtimes)
      .catch((err) => console.error('Lỗi tải suất chiếu:', err));
  }, []);

  // Dữ liệu giá thay đổi thì kết quả cũ không còn đúng
  useEffect(() => {
    setResult(null);
  }, [refreshKey]);

  const handleLookup = async (values) => {
    setLoading(true);
    const showtime = showtimes.find((s) => s.MaSuatChieu === values.showtimeId);
    const context = showtime
      ? `${showtime.DinhDangChieu} · khung ${timeSlotOf(showtime.GioBatDau)} · ${dayjs(showtime.GioBatDau).format('DD/MM/YYYY HH:mm')}`
      : '';
    try {
      const { Gia } = await PriceRuleApi.lookupPrice(values);
      setResult({ price: Gia, context });
    } catch (err) {
      setResult({ error: err.message, context });
    } finally {
      setLoading(false);
    }
  };

  return (
    <Card
      style={{
        backgroundColor: COLORS.bgSurface,
        borderRadius: '10px',
        border: `1px solid ${COLORS.border}`,
        marginTop: '20px'
      }}
      bodyStyle={{ padding: '16px 20px' }}
    >
      <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 4 }}>
        <Calculator size={18} color={COLORS.primary} />
        <span style={{ fontSize: '15px', fontWeight: 600, color: COLORS.text }}>
          Tra giá áp dụng (fn_GiaVeApDung)
        </span>
      </div>
      <div style={{ fontSize: '13px', color: COLORS.textSecondary, marginBottom: 14 }}>
        Xét hiệu lực tại giờ bắt đầu suất chiếu; khung giờ suy ra từ giờ bắt đầu. Giá trước voucher và điểm thưởng.
      </div>

      <Form form={form} layout="vertical" onFinish={handleLookup}>
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'minmax(280px, 2fr) minmax(150px, 1fr) minmax(180px, 1fr) auto',
            gap: '16px',
            alignItems: 'flex-end'
          }}
        >
          <Form.Item
            label="Suất chiếu"
            name="showtimeId"
            rules={[{ required: true, message: 'Chọn suất chiếu' }]}
            style={{ marginBottom: 0 }}
          >
            <Select
              placeholder="Chọn suất chiếu"
              showSearch
              optionFilterProp="label"
              options={showtimes.map((s) => ({
                value: s.MaSuatChieu,
                label: `#${s.MaSuatChieu} · ${s.TenPhim} · ${dayjs(s.GioBatDau).format('DD/MM HH:mm')} · ${s.DinhDangChieu} (${STATUS_LABEL[s.TrangThai] ?? s.TrangThai})`
              }))}
            />
          </Form.Item>
          <Form.Item
            label="Loại ghế"
            name="seatTypeId"
            rules={[{ required: true, message: 'Chọn loại ghế' }]}
            style={{ marginBottom: 0 }}
          >
            <Select
              placeholder="Chọn loại ghế"
              options={seatTypes.map((s) => ({ value: s.MaLoaiGhe, label: s.TenLoaiGhe }))}
            />
          </Form.Item>
          <Form.Item
            label="Loại vé"
            name="ticketTypeId"
            rules={[{ required: true, message: 'Chọn loại vé' }]}
            style={{ marginBottom: 0 }}
          >
            <Select
              placeholder="Chọn loại vé"
              options={ticketTypes.map((t) => ({ value: t.MaLoaiVe, label: t.TenLoaiVe }))}
            />
          </Form.Item>
          <Form.Item style={{ marginBottom: 0 }}>
            <Button type="primary" htmlType="submit" loading={loading}>
              Tra giá
            </Button>
          </Form.Item>
        </div>
      </Form>

      {result && (
        <div
          style={{
            marginTop: 16,
            padding: '12px 16px',
            borderRadius: 8,
            backgroundColor: COLORS.bgElevated,
            border: `1px solid ${result.error ? COLORS.error : COLORS.border}`,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            gap: 16
          }}
        >
          <span style={{ fontSize: '13px', color: COLORS.textSecondary }}>{result.context}</span>
          {result.error ? (
            <span style={{ color: COLORS.error, fontSize: '14px', display: 'flex', alignItems: 'center', gap: 6 }}>
              <AlertCircle size={16} /> {result.error}
            </span>
          ) : (
            <span style={{ fontSize: '22px', fontWeight: 700, color: COLORS.text }}>
              {formatCurrency(result.price)}
            </span>
          )}
        </div>
      )}
    </Card>
  );
};

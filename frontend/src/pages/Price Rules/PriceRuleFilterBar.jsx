import React from 'react';
import { Card, Form, Select, DatePicker, Button, Space } from 'antd';
import { Filter, RotateCcw } from 'lucide-react';
import { FORMAT_OPTIONS, TIME_SLOT_OPTIONS } from '../../utils/Constants.js';
import { COLORS } from '../../Theme.js';

export const PriceRuleFilterBar = ({
  seatTypes = [],
  ticketTypes = [],
  onSearch,
  onReset,
  loading = false
}) => {
  const [form] = Form.useForm();

  const handleFinish = (values) => {
    onSearch({
      format: values.format || undefined,
      timeSlot: values.timeSlot || undefined,
      seatTypeId: values.seatTypeId || undefined,
      ticketTypeId: values.ticketTypeId || undefined,
      activeAt: values.activeAt ? values.activeAt.format('YYYY-MM-DD HH:mm:00') : undefined
    });
  };

  const handleReset = () => {
    form.resetFields();
    onReset();
  };

  return (
    <Card
      style={{
        backgroundColor: COLORS.bgSurface,
        borderRadius: '10px',
        border: `1px solid ${COLORS.border}`,
        marginBottom: '20px'
      }}
      bodyStyle={{ padding: '16px' }}
    >
      <Form form={form} layout="vertical" onFinish={handleFinish} style={{ marginBottom: 0 }}>
        <div
          style={{
            display: 'grid',
            gridTemplateColumns:
              'minmax(110px, 1fr) minmax(130px, 1fr) minmax(140px, 1fr) minmax(170px, 1.2fr) minmax(190px, 1.3fr) auto',
            gap: '16px',
            alignItems: 'flex-end'
          }}
        >
          <Form.Item label="Định dạng" name="format" style={{ marginBottom: 0 }}>
            <Select placeholder="Tất cả" allowClear options={FORMAT_OPTIONS} />
          </Form.Item>

          <Form.Item label="Khung giờ" name="timeSlot" style={{ marginBottom: 0 }}>
            <Select
              placeholder="Tất cả"
              allowClear
              options={TIME_SLOT_OPTIONS.map((t) => ({ value: t.value, label: t.label }))}
            />
          </Form.Item>

          <Form.Item label="Loại ghế" name="seatTypeId" style={{ marginBottom: 0 }}>
            <Select
              placeholder="Tất cả"
              allowClear
              options={seatTypes.map((s) => ({ value: s.MaLoaiGhe, label: s.TenLoaiGhe }))}
            />
          </Form.Item>

          <Form.Item label="Loại vé" name="ticketTypeId" style={{ marginBottom: 0 }}>
            <Select
              placeholder="Tất cả"
              allowClear
              options={ticketTypes.map((t) => ({ value: t.MaLoaiVe, label: t.TenLoaiVe }))}
            />
          </Form.Item>

          <Form.Item
            label="Còn hiệu lực tại"
            name="activeAt"
            tooltip="Chỉ hiện quy tắc có HieuLucTu ≤ mốc này < HieuLucDen"
            style={{ marginBottom: 0 }}
          >
            <DatePicker
              style={{ width: '100%' }}
              showTime={{ format: 'HH:mm' }}
              format="DD/MM/YYYY HH:mm"
              placeholder="Mọi thời điểm"
              allowClear
            />
          </Form.Item>

          <Form.Item style={{ marginBottom: 0 }}>
            <Space>
              <Button icon={<RotateCcw size={15} />} onClick={handleReset} disabled={loading}>
                Đặt lại
              </Button>
              <Button type="primary" icon={<Filter size={15} />} htmlType="submit" loading={loading}>
                Lọc
              </Button>
            </Space>
          </Form.Item>
        </div>
      </Form>
    </Card>
  );
};

import React from 'react';
import { Card, Form, Input, Select, DatePicker, Button, Space } from 'antd';
import { Search, RotateCcw } from 'lucide-react';
import { COLORS } from '../../Theme.js';

export const MovieFilterBar = ({
  genres = [],
  cinemas = [],
  onSearch,
  onReset,
  loading = false
}) => {
  const [form] = Form.useForm();

  const handleFinish = (values) => {
    const formattedValues = {
      keyword: values.keyword?.trim() || undefined,
      genreId: values.genreId || undefined,
      cinemaId: values.cinemaId || undefined,
      date: values.date ? values.date.format('YYYY-MM-DD') : undefined
    };
    onSearch(formattedValues);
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
      <Form
        form={form}
        layout="vertical"
        onFinish={handleFinish}
        style={{ marginBottom: 0 }}
      >
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'minmax(220px, 2fr) minmax(160px, 1fr) minmax(180px, 1fr) minmax(150px, 1fr) auto',
            gap: '16px',
            alignItems: 'flex-end'
          }}
        >
          <Form.Item label="Tên phim" name="keyword" style={{ marginBottom: 0 }}>
            <Input
              placeholder="Nhập tên phim cần tìm..."
              allowClear
              onPressEnter={form.submit}
            />
          </Form.Item>

          <Form.Item label="Thể loại" name="genreId" style={{ marginBottom: 0 }}>
            <Select
              placeholder="Tất cả thể loại"
              allowClear
              options={genres.map((g) => ({
                value: g.MaTheLoai,
                label: g.TenTheLoai
              }))}
            />
          </Form.Item>

          <Form.Item label="Rạp có suất chiếu" name="cinemaId" style={{ marginBottom: 0 }}>
            <Select
              placeholder="Tất cả rạp"
              allowClear
              options={cinemas.map((c) => ({
                value: c.MaRap,
                label: c.Ten
              }))}
            />
          </Form.Item>

          <Form.Item label="Ngày chiếu" name="date" style={{ marginBottom: 0 }}>
            <DatePicker
              style={{ width: '100%' }}
              format="DD/MM/YYYY"
              placeholder="Chọn ngày"
              allowClear
            />
          </Form.Item>

          <Form.Item style={{ marginBottom: 0 }}>
            <Space>
              <Button
                icon={<RotateCcw size={15} />}
                onClick={handleReset}
                disabled={loading}
              >
                Đặt lại
              </Button>
              <Button
                type="primary"
                icon={<Search size={15} />}
                htmlType="submit"
                loading={loading}
              >
                Tìm kiếm
              </Button>
            </Space>
          </Form.Item>
        </div>
      </Form>
    </Card>
  );
};

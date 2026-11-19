import React, { useState, useEffect, useCallback } from 'react';
import { Card, Form, Select, DatePicker, InputNumber, Button, Space, notification } from 'antd';
import { BarChart3, RotateCcw } from 'lucide-react';
import dayjs from 'dayjs';
import { PageTitle } from '../../components/PageTitle.jsx';
import { KpiCards } from './KpiCards.jsx';
import { OccupancyTable } from './OccupancyTable.jsx';
import { StatisticsApi } from '../../api/StatisticsApi.js';
import { MovieApi } from '../../api/MovieApi.js';
import { DEMO_NOW } from '../../utils/Constants.js';
import { COLORS } from '../../Theme.js';

export const OccupancyStatisticsPage = () => {
  const [form] = Form.useForm();
  const [movieOptions, setMovieOptions] = useState([]);
  const [data, setData] = useState([]);
  const [loading, setLoading] = useState(false);

  // Dữ liệu mẫu tập trung vào tháng 11/2026 (khớp DEMO_NOW)
  const [filterValues, setFilterValues] = useState({
    monthYear: dayjs('2026-11-01'),
    movieId: undefined,
    minRate: undefined
  });

  useEffect(() => {
    MovieApi.getMovieOptions()
      .then(setMovieOptions)
      .catch((err) => console.error('Lỗi tải danh sách phim options:', err));
  }, []);

  const fetchData = useCallback((filters) => {
    setLoading(true);

    const month = filters.monthYear ? filters.monthYear.month() + 1 : undefined;
    const year = filters.monthYear ? filters.monthYear.year() : undefined;
    const movieId = filters.movieId || undefined;
    const minRate = filters.minRate !== undefined && filters.minRate !== null ? filters.minRate : undefined;
    const at = DEMO_NOW.format('YYYY-MM-DD HH:mm:ss');

    StatisticsApi.getOccupancyStatistics({
      month,
      year,
      movieId,
      minRate,
      at
    })
      .then((res) => {
        setData(res);
      })
      .catch((err) => {
        notification.error({
          message: 'Lỗi thực thi thống kê',
          description: err.message
        });
      })
      .finally(() => {
        setLoading(false);
      });
  }, []);

  useEffect(() => {
    fetchData(filterValues);
  }, [fetchData, filterValues]);

  const handleFinish = (values) => {
    setFilterValues(values);
    fetchData(values);
  };

  const handleReset = () => {
    const defaultVals = {
      monthYear: dayjs('2026-11-01'),
      movieId: undefined,
      minRate: undefined
    };
    form.setFieldsValue(defaultVals);
    setFilterValues(defaultVals);
    fetchData(defaultVals);
  };

  return (
    <div>
      <PageTitle
        title="Thống kê tỷ lệ lấp đầy ghế"
        subtitle="sp_ThongKeLapDayGhe · ghế DA_DAT + DANG_GIU còn hạn ÷ SucChua · GROUP BY suất chiếu · HAVING tỷ lệ ≥ ngưỡng"
      />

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
          initialValues={{
            monthYear: dayjs('2026-11-01'),
            minRate: undefined
          }}
          onFinish={handleFinish}
          style={{ marginBottom: 0 }}
        >
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: '180px minmax(220px, 1fr) 170px auto',
              gap: '16px',
              alignItems: 'flex-end'
            }}
          >
            <Form.Item label="Tháng / Năm" name="monthYear" style={{ marginBottom: 0 }}>
              <DatePicker
                picker="month"
                format="MM/YYYY"
                placeholder="Tất cả thời gian"
                style={{ width: '100%' }}
                allowClear
              />
            </Form.Item>

            <Form.Item label="Phim" name="movieId" style={{ marginBottom: 0 }}>
              <Select
                placeholder="Tất cả phim"
                allowClear
                options={movieOptions.map((m) => ({
                  value: m.MaPhim,
                  label: m.TenPhim
                }))}
              />
            </Form.Item>

            <Form.Item
              label="Tỷ lệ tối thiểu (%)"
              name="minRate"
              rules={[
                {
                  validator: (_, value) => {
                    if (value !== undefined && value !== null && value !== '') {
                      if (value < 0 || value > 100) {
                        return Promise.reject(new Error('Tỷ lệ phải từ 0 đến 100'));
                      }
                    }
                    return Promise.resolve();
                  }
                }
              ]}
              style={{ marginBottom: 0 }}
            >
              <InputNumber
                style={{ width: '100%' }}
                placeholder="Ví dụ: 10"
                min={0}
                max={100}
                step={5}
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
                  icon={<BarChart3 size={15} />}
                  htmlType="submit"
                  loading={loading}
                >
                  Xem thống kê
                </Button>
              </Space>
            </Form.Item>
          </div>
        </Form>
      </Card>

      <KpiCards data={data} />

      <OccupancyTable data={data} loading={loading} />
    </div>
  );
};

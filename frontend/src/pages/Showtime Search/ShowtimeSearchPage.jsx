import React, { useState, useEffect, useCallback } from 'react';
import { Card, Form, Input, Select, Button, Empty, Spin } from 'antd';
import { Search } from 'lucide-react';
import dayjs from 'dayjs';
import { PageTitle } from '../../components/PageTitle.jsx';
import { DateStrip } from './DateStrip.jsx';
import { MovieShowtimeCard } from './MovieShowtimeCard.jsx';
import { ShowtimeDetailPanel } from './ShowtimeDetailPanel.jsx';
import { LookupApi } from '../../api/LookupApi.js';
import { MovieApi } from '../../api/MovieApi.js';
import { ShowtimeApi } from '../../api/ShowtimeApi.js';
import { DEMO_NOW } from '../../utils/Constants.js';
import { COLORS } from '../../Theme.js';

const WEEKDAYS = ['Chủ Nhật', 'Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy'];

export const ShowtimeSearchPage = () => {
  const [form] = Form.useForm();
  const [cinemas, setCinemas] = useState([]);
  const [genres, setGenres] = useState([]);

  // Dữ liệu mẫu tập trung ở tuần 07/11/2026 (khớp DEMO_NOW)
  const [selectedDate, setSelectedDate] = useState(dayjs('2026-11-07'));
  const [selectedCinemaId, setSelectedCinemaId] = useState(1);
  const [selectedGenreId, setSelectedGenreId] = useState(undefined);
  const [keyword, setKeyword] = useState('');

  const [moviesWithShowtimes, setMoviesWithShowtimes] = useState([]);
  const [loading, setLoading] = useState(false);
  const [selectedShowtimeId, setSelectedShowtimeId] = useState(null);

  useEffect(() => {
    LookupApi.getCinemas().then((list) => {
      setCinemas(list);
      if (list.length > 0 && !selectedCinemaId) {
        setSelectedCinemaId(list[0].MaRap);
      }
    });
    LookupApi.getGenres().then(setGenres);
  }, [selectedCinemaId]);

  const loadData = useCallback(async () => {
    if (!selectedCinemaId || !selectedDate) return;

    setLoading(true);
    const dateStr = selectedDate.format('YYYY-MM-DD');

    try {
      const [moviesRes, showtimesRes] = await Promise.all([
        MovieApi.searchMovies({
          cinemaId: selectedCinemaId,
          date: dateStr,
          keyword: keyword?.trim() || undefined,
          genreId: selectedGenreId || undefined
        }),
        ShowtimeApi.getShowtimes({
          cinemaId: selectedCinemaId,
          date: dateStr
        })
      ]);

      const showtimeMap = {};
      showtimesRes.forEach((st) => {
        if (!showtimeMap[st.MaPhim]) {
          showtimeMap[st.MaPhim] = [];
        }
        showtimeMap[st.MaPhim].push(st);
      });

      const combined = moviesRes
        .filter((m) => showtimeMap[m.MaPhim] && showtimeMap[m.MaPhim].length > 0)
        .map((m) => ({
          ...m,
          Showtimes: showtimeMap[m.MaPhim]
        }));

      setMoviesWithShowtimes(combined);
    } catch (err) {
      console.error('Lỗi tải dữ liệu suất chiếu:', err);
    } finally {
      setLoading(false);
    }
  }, [selectedCinemaId, selectedDate, keyword, selectedGenreId]);

  useEffect(() => {
    loadData();
  }, [loadData]);

  const handleSearchSubmit = (values) => {
    setKeyword(values.keyword || '');
    setSelectedCinemaId(values.cinemaId || 1);
    setSelectedGenreId(values.genreId);
  };

  const currentCinema = cinemas.find((c) => c.MaRap === selectedCinemaId);
  const dayName = selectedDate ? WEEKDAYS[selectedDate.day()] : '';

  return (
    <div>
      <PageTitle
        title="Tìm phim & suất chiếu"
        subtitle="Lọc theo tên, rạp, ngày (sp_SearchMovies) · Bấm vào giờ chiếu để tra giá vé (fn_GiaVeApDung)"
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
          initialValues={{ cinemaId: 1 }}
          onFinish={handleSearchSubmit}
          style={{ marginBottom: 0 }}
        >
          <div
            style={{
              display: 'grid',
              gridTemplateColumns: '1.5fr 1fr 1fr auto',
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

            <Form.Item
              label="Cụm rạp"
              name="cinemaId"
              rules={[{ required: true, message: 'Vui lòng chọn rạp' }]}
              style={{ marginBottom: 0 }}
            >
              <Select
                placeholder="Chọn rạp"
                options={cinemas.map((c) => ({
                  value: c.MaRap,
                  label: c.Ten
                }))}
                onChange={(val) => {
                  setSelectedCinemaId(val);
                }}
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
                onChange={(val) => {
                  setSelectedGenreId(val);
                }}
              />
            </Form.Item>

            <Form.Item style={{ marginBottom: 0 }}>
              <Button type="primary" icon={<Search size={16} />} htmlType="submit">
                Tìm kiếm
              </Button>
            </Form.Item>
          </div>
        </Form>
      </Card>

      <DateStrip
        selectedDate={selectedDate}
        onSelectDate={(d) => {
          setSelectedDate(d);
          setSelectedShowtimeId(null);
        }}
      />

      <div
        style={{
          fontSize: '14px',
          color: COLORS.textSecondary,
          marginBottom: '16px',
          fontWeight: 500
        }}
      >
        <strong style={{ color: COLORS.text }}>{moviesWithShowtimes.length}</strong> phim có suất chiếu ·{' '}
        {currentCinema ? currentCinema.Ten : 'CGV'} · {dayName}, {selectedDate.format('DD/MM/YYYY')}
      </div>

      <div style={{ display: 'flex', gap: '24px', alignItems: 'flex-start' }}>
        <div style={{ flex: 1, minWidth: 0 }}>
          <Spin spinning={loading}>
            {moviesWithShowtimes.length === 0 && !loading ? (
              <Card
                style={{
                  backgroundColor: COLORS.bgSurface,
                  borderRadius: '10px',
                  border: `1px solid ${COLORS.border}`,
                  padding: '40px 0'
                }}
              >
                <Empty description="Không có suất chiếu phù hợp với điều kiện tìm kiếm" />
              </Card>
            ) : (
              moviesWithShowtimes.map((movie) => (
                <MovieShowtimeCard
                  key={movie.MaPhim}
                  movie={movie}
                  showtimes={movie.Showtimes}
                  selectedShowtimeId={selectedShowtimeId}
                  onSelectShowtime={(stId) => setSelectedShowtimeId(stId)}
                />
              ))
            )}
          </Spin>
        </div>

        {selectedShowtimeId && (
          <ShowtimeDetailPanel
            showtimeId={selectedShowtimeId}
            onClose={() => setSelectedShowtimeId(null)}
          />
        )}
      </div>
    </div>
  );
};

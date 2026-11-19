import React, { useState } from 'react';
import { Card, Divider } from 'antd';
import { Film } from 'lucide-react';
import dayjs from 'dayjs';
import { AgeTag } from '../../components/AgeTag.jsx';
import { DEMO_NOW } from '../../utils/Constants.js';
import { COLORS } from '../../Theme.js';

export const MovieShowtimeCard = ({
  movie,
  showtimes = [],
  selectedShowtimeId,
  onSelectShowtime
}) => {
  const [imageError, setImageError] = useState(false);

  const formatGroups = showtimes.reduce((acc, st) => {
    const fmt = st.DinhDangChieu || '2D';
    if (!acc[fmt]) acc[fmt] = [];
    acc[fmt].push(st);
    return acc;
  }, {});

  return (
    <Card
      style={{
        backgroundColor: COLORS.bgSurface,
        borderRadius: '10px',
        border: `1px solid ${COLORS.border}`,
        marginBottom: '16px'
      }}
      bodyStyle={{ padding: '16px' }}
    >
      <div style={{ display: 'flex', gap: '20px' }}>
        <div
          style={{
            width: '96px',
            minWidth: '96px',
            height: '144px',
            borderRadius: '6px',
            backgroundColor: COLORS.bgElevated,
            overflow: 'hidden',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            border: `1px solid ${COLORS.border}`
          }}
        >
          {movie.Poster && !imageError ? (
            <img
              src={movie.Poster}
              alt={movie.TenPhim}
              onError={() => setImageError(true)}
              style={{ width: '100%', height: '100%', objectFit: 'cover' }}
            />
          ) : (
            <Film size={36} color={COLORS.textDisabled} />
          )}
        </div>

        <div style={{ flex: 1, minWidth: 0 }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
            <span style={{ fontSize: '18px', fontWeight: 600, color: COLORS.text }}>
              {movie.TenPhim}
            </span>
            <AgeTag age={movie.GioHanDoTuoi || movie.GioiHanDoTuoi} />
            <span style={{ fontSize: '13px', color: COLORS.textSecondary }}>
              {movie.ThoiLuong} phút · {movie.NgonNgu}
            </span>
          </div>

          {movie.TheLoai && (
            <div style={{ fontSize: '13px', color: COLORS.textSecondary, marginTop: '4px' }}>
              {movie.TheLoai}
            </div>
          )}

          <Divider style={{ margin: '12px 0', borderColor: COLORS.border }} />

          <div style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
            {Object.entries(formatGroups).map(([fmt, list]) => (
              <div key={fmt} style={{ display: 'flex', alignItems: 'center', gap: '12px', flexWrap: 'wrap' }}>
                <span
                  style={{
                    fontSize: '12px',
                    fontWeight: 700,
                    color: COLORS.primary,
                    width: '50px',
                    textTransform: 'uppercase'
                  }}
                >
                  {fmt}
                </span>

                <div style={{ display: 'flex', gap: '10px', flexWrap: 'wrap' }}>
                  {list.map((st) => {
                    const isSelected = selectedShowtimeId === st.MaSuatChieu;
                    const startTime = dayjs(st.GioBatDau);
                    const isPast = startTime.isBefore(DEMO_NOW);

                    return (
                      <button
                        key={st.MaSuatChieu}
                        onClick={() => onSelectShowtime(st.MaSuatChieu)}
                        style={{
                          minWidth: '76px',
                          padding: '6px 12px',
                          borderRadius: '6px',
                          border: isSelected
                            ? `2px solid ${COLORS.primary}`
                            : `1px solid ${COLORS.border}`,
                          backgroundColor: isSelected ? COLORS.primary : COLORS.bgElevated,
                          cursor: 'pointer',
                          textAlign: 'center',
                          transition: 'all 0.2s'
                        }}
                      >
                        <div
                          style={{
                            fontSize: '14px',
                            fontWeight: 600,
                            color: isSelected
                              ? '#FFFFFF'
                              : isPast
                              ? COLORS.textDisabled
                              : COLORS.text
                          }}
                        >
                          {startTime.format('HH:mm')}
                        </div>
                        <div
                          style={{
                            fontSize: '11px',
                            color: isSelected ? '#F5F5F5' : COLORS.textSecondary,
                            marginTop: '2px'
                          }}
                        >
                          P.{st.SoPhong}
                        </div>
                      </button>
                    );
                  })}
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </Card>
  );
};

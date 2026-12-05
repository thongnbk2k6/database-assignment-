import React from 'react';
import { Card } from 'antd';
import { Film, Ticket, Armchair, Percent } from 'lucide-react';
import { formatPercent } from '../../utils/Format.js';
import { COLORS } from '../../Theme.js';

export const KpiCards = ({ data = [] }) => {
  const totalShowtimes = data.length;

  const totalSold = data.reduce(
    (sum, row) => sum + Number(row.SoGheDaBan || 0),
    0
  );
  const totalHolding = data.reduce(
    (sum, row) => sum + Number(row.SoGheDangGiu || 0),
    0
  );
  const totalCapacity = data.reduce(
    (sum, row) => sum + Number(row.SucChua || 0),
    0
  );

  const avgOccupancy =
    totalCapacity > 0
      ? ((totalSold + totalHolding) / totalCapacity) * 100
      : 0;

  const cards = [
    {
      title: 'Suất chiếu',
      value: totalShowtimes,
      color: COLORS.text,
      icon: <Film size={20} color={COLORS.textSecondary} />,
      subtext: 'suất thỏa điều kiện lọc'
    },
    {
      title: 'Ghế đã bán',
      value: totalSold,
      color: COLORS.primary,
      icon: <Ticket size={20} color={COLORS.primary} />,
      subtext: 'vé thanh toán thành công'
    },
    {
      title: 'Ghế đang giữ',
      value: totalHolding,
      color: COLORS.warning,
      icon: <Armchair size={20} color={COLORS.warning} />,
      subtext: 'đang trong thời hạn giữ'
    },
    {
      title: 'Tỷ lệ lấp đầy TB',
      value: formatPercent(avgOccupancy),
      color: COLORS.text,
      icon: <Percent size={20} color={COLORS.info} />,
      subtext: `${totalSold + totalHolding} / ${totalCapacity} ghế`
    }
  ];

  return (
    <div
      style={{
        display: 'grid',
        gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
        gap: '16px',
        marginBottom: '20px'
      }}
    >
      {cards.map((c, idx) => (
        <Card
          key={idx}
          style={{
            backgroundColor: COLORS.bgSurface,
            borderRadius: '10px',
            border: `1px solid ${COLORS.border}`
          }}
          bodyStyle={{ padding: '20px' }}
        >
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px' }}>
            <span style={{ fontSize: '13px', color: COLORS.textSecondary, fontWeight: 500 }}>
              {c.title}
            </span>
            {c.icon}
          </div>
          <div
            style={{
              fontSize: '28px',
              fontWeight: 700,
              color: c.color,
              lineHeight: 1.2
            }}
          >
            {c.value}
          </div>
          <div style={{ fontSize: '12px', color: COLORS.textSecondary, marginTop: '6px' }}>
            {c.subtext}
          </div>
        </Card>
      ))}
    </div>
  );
};

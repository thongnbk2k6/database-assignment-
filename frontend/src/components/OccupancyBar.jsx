import React from 'react';
import { formatPercent } from '../utils/Format.js';
import { COLORS } from '../Theme.js';

/** Thanh 2 đoạn: đỏ (ghế đã bán) và vàng (ghế đang giữ còn hạn). */
export const OccupancyBar = ({
  capacity = 0,
  sold = 0,
  holding = 0,
  rate = 0
}) => {
  const cap = Number(capacity) || 1;
  const soldPercent = Math.min(100, Math.max(0, (Number(sold) / cap) * 100));
  const holdPercent = Math.min(
    100 - soldPercent,
    Math.max(0, (Number(holding) / cap) * 100)
  );

  return (
    <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
      <div
        style={{
          width: '130px',
          height: '8px',
          borderRadius: '4px',
          backgroundColor: COLORS.bgElevated,
          position: 'relative',
          overflow: 'hidden',
          display: 'flex'
        }}
      >
        <div
          style={{
            width: `${soldPercent}%`,
            height: '100%',
            backgroundColor: COLORS.primary
          }}
        />
        <div
          style={{
            width: `${holdPercent}%`,
            height: '100%',
            backgroundColor: COLORS.warning
          }}
        />
      </div>
      <span
        style={{
          fontSize: '13px',
          fontWeight: 600,
          color: rate >= 50 ? COLORS.primary : COLORS.text,
          minWidth: '55px'
        }}
      >
        {formatPercent(rate)}
      </span>
    </div>
  );
};

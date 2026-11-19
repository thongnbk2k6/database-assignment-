import React from 'react';
import { DatePicker } from 'antd';
import dayjs from 'dayjs';
import { DEMO_NOW } from '../../utils/Constants.js';
import { COLORS } from '../../Theme.js';

const WEEKDAYS = ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'];

export const DateStrip = ({ selectedDate, onSelectDate }) => {
  const baseDate = DEMO_NOW.startOf('day');
  const days = Array.from({ length: 7 }, (_, i) => baseDate.add(i, 'day'));

  const isSelected = (d) => selectedDate && d.isSame(selectedDate, 'day');

  return (
    <div
      style={{
        display: 'flex',
        alignItems: 'center',
        gap: '12px',
        overflowX: 'auto',
        paddingBottom: '8px',
        marginBottom: '20px'
      }}
    >
      {days.map((d) => {
        const active = isSelected(d);
        const dayOfWeek = WEEKDAYS[d.day()];
        const dayMonth = d.format('DD/MM');

        return (
          <button
            key={d.format('YYYY-MM-DD')}
            onClick={() => onSelectDate(d)}
            style={{
              width: '72px',
              height: '56px',
              borderRadius: '8px',
              border: active ? `2px solid ${COLORS.primary}` : `1px solid ${COLORS.border}`,
              backgroundColor: active ? COLORS.primary : COLORS.bgSurface,
              color: active ? '#FFFFFF' : COLORS.text,
              cursor: 'pointer',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
              transition: 'all 0.2s'
            }}
          >
            <span
              style={{
                fontSize: '13px',
                fontWeight: 600,
                color: active ? '#FFFFFF' : COLORS.textSecondary
              }}
            >
              {dayOfWeek}
            </span>
            <span
              style={{
                fontSize: '13px',
                fontWeight: 700,
                marginTop: '2px'
              }}
            >
              {dayMonth}
            </span>
          </button>
        );
      })}

      <div style={{ marginLeft: '4px', flexShrink: 0 }}>
        <DatePicker
          value={selectedDate}
          onChange={(val) => val && onSelectDate(val)}
          format="DD/MM/YYYY"
          placeholder="Chọn ngày khác"
          style={{ height: '56px', minWidth: '150px' }}
          allowClear={false}
        />
      </div>
    </div>
  );
};

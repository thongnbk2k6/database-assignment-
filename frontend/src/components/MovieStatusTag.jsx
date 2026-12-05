import React from 'react';
import { STATUS_OPTIONS, STATUS_COLOR_MAP } from '../utils/Constants.js';

export const MovieStatusTag = ({ status }) => {
  const option = STATUS_OPTIONS.find((o) => o.value === status);
  const label = option ? option.label : status;
  const styleConfig = STATUS_COLOR_MAP[status] || STATUS_COLOR_MAP.SAP_CHIEU;

  return (
    <span
      style={{
        display: 'inline-flex',
        alignItems: 'center',
        padding: '2px 10px',
        borderRadius: '12px',
        fontSize: '12px',
        fontWeight: 500,
        backgroundColor: styleConfig.bg,
        color: styleConfig.text,
        border: `1px solid ${styleConfig.border}`
      }}
    >
      {label}
    </span>
  );
};

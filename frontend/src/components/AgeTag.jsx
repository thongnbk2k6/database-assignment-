import React from 'react';
import { AGE_COLOR_MAP } from '../utils/Constants.js';

export const AgeTag = ({ age }) => {
  const styleConfig = AGE_COLOR_MAP[age] || AGE_COLOR_MAP.P;

  return (
    <span
      style={{
        display: 'inline-flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: '2px 8px',
        borderRadius: '4px',
        fontSize: '12px',
        fontWeight: 600,
        backgroundColor: styleConfig.bg,
        color: styleConfig.text,
        border: `1px solid ${styleConfig.border}`,
        lineHeight: '16px'
      }}
    >
      {age || 'P'}
    </span>
  );
};

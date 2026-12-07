import React from 'react';
import { useLocation } from 'react-router-dom';
import { Breadcrumb } from 'antd';
import { COLORS } from '../Theme.js';

export const AppHeader = () => {
  const location = useLocation();

  const getPageTitle = (pathname) => {
    if (pathname.startsWith('/movies')) return 'Quản lý phim';
    if (pathname.startsWith('/showtimes')) return 'Tìm suất chiếu';
    if (pathname.startsWith('/price-rules')) return 'Quy tắc giá vé';
    if (pathname.startsWith('/statistics')) return 'Thống kê lấp đầy';
    return 'Tổng quan';
  };

  const pageTitle = getPageTitle(location.pathname);

  return (
    <header
      style={{
        height: '64px',
        backgroundColor: COLORS.bgSurface,
        borderBottom: `1px solid ${COLORS.border}`,
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'space-between',
        padding: '0 32px',
        position: 'sticky',
        top: 0,
        zIndex: 9
      }}
    >
      <Breadcrumb
        items={[
          { title: <span style={{ color: COLORS.textSecondary }}>Trang quản trị</span> },
          { title: <span style={{ color: COLORS.text, fontWeight: 500 }}>{pageTitle}</span> }
        ]}
      />

      <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
        <div style={{ textAlign: 'right' }}>
          <div style={{ fontSize: '14px', fontWeight: 600, color: COLORS.text, lineHeight: 1.2 }}>
            Admin
          </div>
          <div style={{ fontSize: '12px', color: COLORS.textSecondary }}>
            Quản trị hệ thống
          </div>
        </div>
        <div
          style={{
            width: '36px',
            height: '36px',
            borderRadius: '50%',
            backgroundColor: COLORS.bgElevated,
            border: `2px solid ${COLORS.primary}`,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            color: COLORS.text,
            fontWeight: 700,
            fontSize: '13px'
          }}
        >
          AD
        </div>
      </div>
    </header>
  );
};

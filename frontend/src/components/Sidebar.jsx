import React from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import { Film, Search, BarChart3, Clapperboard, Tags } from 'lucide-react';
import { COLORS } from '../Theme.js';

export const Sidebar = () => {
  const location = useLocation();
  const navigate = useNavigate();
  const menuItems = [
    { key: '/movies', label: 'Quản lý phim', icon: <Film size={18} /> },
    { key: '/showtimes', label: 'Tìm suất chiếu', icon: <Search size={18} /> },
    { key: '/price-rules', label: 'Quy tắc giá vé', icon: <Tags size={18} /> },
    { key: '/statistics', label: 'Thống kê lấp đầy', icon: <BarChart3 size={18} /> }
  ];

  const currentPath = '/' + location.pathname.split('/')[1];

  return (
    <aside
      style={{
        width: '248px',
        minWidth: '248px',
        backgroundColor: COLORS.bgSurface,
        borderRight: `1px solid ${COLORS.border}`,
        display: 'flex',
        flexDirection: 'column',
        height: '100vh',
        position: 'sticky',
        top: 0,
        padding: '20px 16px',
        zIndex: 10
      }}
    >
      <div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '12px', marginBottom: '32px' }}>
          <div
            style={{
              width: '40px',
              height: '40px',
              borderRadius: '10px',
              backgroundColor: COLORS.primary,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: '#FFFFFF'
            }}
          >
            <Clapperboard size={22} />
          </div>
          <div>
            <div style={{ fontSize: '18px', fontWeight: 600, color: COLORS.text, lineHeight: 1.2 }}>
              CineAdmin
            </div>
            <div style={{ fontSize: '12px', color: COLORS.textSecondary, marginTop: '2px' }}>
              BTL2 · Hệ CSDL
            </div>
          </div>
        </div>

        <div
          style={{
            fontSize: '11px',
            fontWeight: 600,
            color: COLORS.textSecondary,
            textTransform: 'uppercase',
            letterSpacing: '0.05em',
            padding: '0 8px',
            marginBottom: '8px'
          }}
        >
          QUẢN TRỊ
        </div>

        <nav style={{ display: 'flex', flexDirection: 'column', gap: '4px' }}>
          {menuItems.map((item) => {
            const isActive = currentPath === item.key;
            return (
              <button
                key={item.key}
                onClick={() => navigate(item.key)}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  gap: '12px',
                  width: '100%',
                  height: '40px',
                  padding: '0 12px',
                  borderRadius: '6px',
                  border: 'none',
                  cursor: 'pointer',
                  fontSize: '14px',
                  fontWeight: isActive ? 600 : 500,
                  backgroundColor: isActive ? COLORS.primary : 'transparent',
                  color: isActive ? '#FFFFFF' : COLORS.text,
                  transition: 'background-color 0.2s, color 0.2s',
                  textAlign: 'left'
                }}
                onMouseEnter={(e) => {
                  if (!isActive) {
                    e.currentTarget.style.backgroundColor = COLORS.bgElevated;
                  }
                }}
                onMouseLeave={(e) => {
                  if (!isActive) {
                    e.currentTarget.style.backgroundColor = 'transparent';
                  }
                }}
              >
                {item.icon}
                <span>{item.label}</span>
              </button>
            );
          })}
        </nav>
      </div>

    </aside>
  );
};

import React from 'react';
import { Outlet } from 'react-router-dom';
import { Layout } from 'antd';
import { Sidebar } from '../components/Sidebar.jsx';
import { AppHeader } from '../components/AppHeader.jsx';
import { COLORS } from '../Theme.js';

const { Content } = Layout;

export const AppLayout = () => {
  return (
    <div style={{ display: 'flex', minHeight: '100vh', backgroundColor: COLORS.bgMain }}>
      <Sidebar />
      <div style={{ flex: 1, display: 'flex', flexDirection: 'column', minWidth: 0 }}>
        <AppHeader />
        <Content style={{ padding: '28px 32px', minHeight: 'calc(100vh - 64px)' }}>
          <Outlet />
        </Content>
      </div>
    </div>
  );
};

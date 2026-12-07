import React from 'react';
import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import { ConfigProvider } from 'antd';
import viVN from 'antd/locale/vi_VN';
import dayjs from 'dayjs';
import 'dayjs/locale/vi';

import { customTheme } from './Theme.js';
import { AppLayout } from './layouts/AppLayout.jsx';
import { MovieManagementPage } from './pages/Movie Management/MovieManagementPage.jsx';
import { ShowtimeSearchPage } from './pages/Showtime Search/ShowtimeSearchPage.jsx';
import { OccupancyStatisticsPage } from './pages/Statistics/OccupancyStatisticsPage.jsx';
import { PriceRuleManagementPage } from './pages/Price Rules/PriceRuleManagementPage.jsx';
import './styles/Global.css';

dayjs.locale('vi');

// Áp theme tối + locale cho các API tĩnh (notification, Modal.confirm, message) vốn nằm ngoài cây ConfigProvider
ConfigProvider.config({
  holderRender: (children) => (
    <ConfigProvider theme={customTheme} locale={viVN}>
      {children}
    </ConfigProvider>
  )
});

export function App() {
  return (
    <ConfigProvider theme={customTheme} locale={viVN}>
      <BrowserRouter>
        <Routes>
          <Route path="/" element={<AppLayout />}>
            <Route index element={<Navigate to="/movies" replace />} />
            <Route path="movies" element={<MovieManagementPage />} />
            <Route path="showtimes" element={<ShowtimeSearchPage />} />
            <Route path="price-rules" element={<PriceRuleManagementPage />} />
            <Route path="statistics" element={<OccupancyStatisticsPage />} />
            <Route path="*" element={<Navigate to="/movies" replace />} />
          </Route>
        </Routes>
      </BrowserRouter>
    </ConfigProvider>
  );
}

export default App;

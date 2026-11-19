import React from 'react';
import { Table, Tag } from 'antd';
import { OccupancyBar } from '../../components/OccupancyBar.jsx';
import { formatDateTime } from '../../utils/Format.js';
import { COLORS } from '../../Theme.js';

export const OccupancyTable = ({ data = [], loading = false }) => {
  const columns = [
    {
      title: 'Mã',
      dataIndex: 'MaSuatChieu',
      key: 'MaSuatChieu',
      width: 64,
      render: (val) => (
        <span style={{ color: COLORS.textSecondary, fontWeight: 500 }}>
          #{val}
        </span>
      )
    },
    {
      title: 'Phim',
      width: 210,
      dataIndex: 'TenPhim',
      key: 'TenPhim',
      render: (text) => (
        <span style={{ fontWeight: 600, color: COLORS.text }}>
          {text}
        </span>
      )
    },
    {
      title: 'Rạp & Phòng',
      key: 'RapPhong',
      width: 205,
      render: (_, record) => (
        <div>
          <div style={{ color: COLORS.text, fontSize: '13px', whiteSpace: 'nowrap' }}>
            {record.TenRap}
          </div>
          <div style={{ color: COLORS.textSecondary, fontSize: '12px' }}>
            Phòng {record.SoPhong} ({record.LoaiPhong})
          </div>
        </div>
      )
    },
    {
      title: 'Giờ chiếu',
      dataIndex: 'GioBatDau',
      key: 'GioBatDau',
      width: 116,
      render: (val) => formatDateTime(val)
    },
    {
      title: 'Trạng thái',
      dataIndex: 'TrangThai',
      key: 'TrangThai',
      width: 100,
      render: (val) => (
        <Tag color={val === 'MO_BAN' ? 'success' : 'default'} style={{ margin: 0 }}>
          {val === 'MO_BAN' ? 'Mở bán' : val === 'DA_CHIEU' ? 'Đã chiếu' : 'Đã hủy'}
        </Tag>
      )
    },
    {
      title: 'Sức chứa',
      dataIndex: 'SucChua',
      key: 'SucChua',
      width: 92,
      align: 'right',
      render: (val) => (
        <span style={{ color: COLORS.textSecondary }}>{val}</span>
      )
    },
    {
      title: 'Đã bán',
      dataIndex: 'SoGheDaBan',
      key: 'SoGheDaBan',
      width: 72,
      align: 'right',
      render: (val) => (
        <span style={{ fontWeight: 600, color: COLORS.primary }}>{val}</span>
      )
    },
    {
      title: 'Đang giữ',
      dataIndex: 'SoGheDangGiu',
      key: 'SoGheDangGiu',
      width: 84,
      align: 'right',
      render: (val) => {
        const num = Number(val || 0);
        return (
          <span
            style={{
              fontWeight: num > 0 ? 600 : 400,
              color: num > 0 ? COLORS.warning : COLORS.textDisabled
            }}
          >
            {num}
          </span>
        );
      }
    },
    {
      title: 'Tỷ lệ lấp đầy',
      key: 'TyLeLapDay',
      width: 184,
      sorter: (a, b) => Number(a.TyLeLapDay) - Number(b.TyLeLapDay),
      render: (_, record) => (
        <OccupancyBar
          capacity={record.SucChua}
          sold={record.SoGheDaBan}
          holding={record.SoGheDangGiu}
          rate={Number(record.TyLeLapDay)}
        />
      )
    }
  ];

  return (
    <div
      style={{
        backgroundColor: COLORS.bgSurface,
        borderRadius: '10px',
        border: `1px solid ${COLORS.border}`,
        overflow: 'hidden'
      }}
    >
      <Table
        columns={columns}
        dataSource={data}
        rowKey="MaSuatChieu"
        loading={loading}
        size="middle"
        pagination={false}
      />

      <div
        style={{
          padding: '12px 20px',
          borderTop: `1px solid ${COLORS.border}`,
          display: 'flex',
          alignItems: 'center',
          gap: '24px',
          fontSize: '12px',
          color: COLORS.textSecondary,
          backgroundColor: COLORS.bgElevated
        }}
      >
        <span style={{ fontWeight: 600, color: COLORS.text }}>Chú thích thanh tiến trình:</span>
        <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
          <div style={{ width: '12px', height: '12px', borderRadius: '2px', backgroundColor: COLORS.primary }} />
          <span>Ghế đã bán (DA_DAT)</span>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
          <div style={{ width: '12px', height: '12px', borderRadius: '2px', backgroundColor: COLORS.warning }} />
          <span>Ghế đang giữ hợp lệ (DANG_GIU & còn hạn)</span>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
          <div style={{ width: '12px', height: '12px', borderRadius: '2px', backgroundColor: COLORS.bgElevated, border: `1px solid ${COLORS.border}` }} />
          <span>Ghế trống</span>
        </div>
      </div>
    </div>
  );
};

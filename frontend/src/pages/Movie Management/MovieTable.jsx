import React from 'react';
import { Table, Button, Space, Tooltip } from 'antd';
import { Pencil, Trash2 } from 'lucide-react';
import { AgeTag } from '../../components/AgeTag.jsx';
import { MovieStatusTag } from '../../components/MovieStatusTag.jsx';
import { formatDate } from '../../utils/Format.js';
import { COLORS } from '../../Theme.js';

export const MovieTable = ({
  movies = [],
  loading = false,
  onEdit,
  onDelete
}) => {
  const columns = [
    {
      title: 'Mã',
      dataIndex: 'MaPhim',
      key: 'MaPhim',
      width: 70,
      render: (val) => (
        <span style={{ color: COLORS.textSecondary, fontWeight: 500 }}>
          #{val}
        </span>
      )
    },
    {
      title: 'Tên phim',
      dataIndex: 'TenPhim',
      key: 'TenPhim',
      sorter: (a, b) => (a.TenPhim || '').localeCompare(b.TenPhim || '', 'vi'),
      render: (text, record) => (
        <div>
          <div style={{ fontWeight: 600, color: COLORS.text, fontSize: '14px' }}>
            {text}
          </div>
          {record.TheLoai && (
            <div
              style={{
                fontSize: '12px',
                color: COLORS.textSecondary,
                marginTop: '2px'
              }}
            >
              {record.TheLoai}
            </div>
          )}
        </div>
      )
    },
    {
      title: 'Thời lượng',
      dataIndex: 'ThoiLuong',
      key: 'ThoiLuong',
      width: 120,
      sorter: (a, b) => a.ThoiLuong - b.ThoiLuong,
      render: (val) => `${val} phút`
    },
    {
      title: 'Khởi chiếu',
      dataIndex: 'NgayKhoiChieu',
      key: 'NgayKhoiChieu',
      width: 130,
      defaultSortOrder: 'descend',
      sorter: (a, b) => new Date(a.NgayKhoiChieu) - new Date(b.NgayKhoiChieu),
      render: (val) => formatDate(val)
    },
    {
      title: 'Ngôn ngữ',
      dataIndex: 'NgonNgu',
      key: 'NgonNgu',
      width: 120
    },
    {
      title: 'Độ tuổi',
      dataIndex: 'GioiHanDoTuoi',
      key: 'GioiHanDoTuoi',
      width: 90,
      render: (val) => <AgeTag age={val} />
    },
    {
      title: 'Trạng thái',
      dataIndex: 'TrangThaiChieu',
      key: 'TrangThaiChieu',
      width: 140,
      filters: [
        { text: 'Sắp chiếu', value: 'SAP_CHIEU' },
        { text: 'Đang chiếu', value: 'DANG_CHIEU' },
        { text: 'Ngừng chiếu', value: 'NGUNG_CHIEU' }
      ],
      onFilter: (value, record) => record.TrangThaiChieu === value,
      render: (val) => <MovieStatusTag status={val} />
    },
    {
      title: 'Thao tác',
      key: 'action',
      width: 110,
      align: 'center',
      render: (_, record) => (
        <Space size="small">
          <Tooltip title="Chỉnh sửa thông tin phim">
            <Button
              type="text"
              size="small"
              icon={<Pencil size={16} color={COLORS.textSecondary} />}
              onClick={() => onEdit(record)}
            />
          </Tooltip>
          <Tooltip title="Xóa phim">
            <Button
              type="text"
              size="small"
              icon={<Trash2 size={16} color={COLORS.error} />}
              onClick={() => onDelete(record)}
            />
          </Tooltip>
        </Space>
      )
    }
  ];

  return (
    <Table
      columns={columns}
      dataSource={movies}
      rowKey="MaPhim"
      loading={loading}
      size="middle"
      pagination={{
        pageSize: 8,
        showSizeChanger: false,
        showTotal: (total, range) => (
          <span style={{ color: COLORS.textSecondary, fontSize: '13px' }}>
            Hiển thị {range[0]}–{range[1]} / {total} phim
          </span>
        )
      }}
      style={{
        backgroundColor: COLORS.bgSurface,
        borderRadius: '10px',
        border: `1px solid ${COLORS.border}`,
        overflow: 'hidden'
      }}
    />
  );
};

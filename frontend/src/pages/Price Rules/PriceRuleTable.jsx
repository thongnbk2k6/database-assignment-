import React from 'react';
import { Table, Button, Space, Tooltip, Tag } from 'antd';
import { Pencil, Trash2, CalendarPlus } from 'lucide-react';
import dayjs from 'dayjs';
import { formatCurrency } from '../../utils/Format.js';
import { DEMO_NOW, FORMAT_OPTIONS, TIME_SLOT_OPTIONS } from '../../utils/Constants.js';
import { COLORS } from '../../Theme.js';

const FORMAT_COLOR = { '2D': 'default', '3D': 'blue', IMAX: 'purple', '4DX': 'magenta' };

const formatDateTimeFull = (value) => dayjs(value).format('DD/MM/YYYY HH:mm');

/** Tình trạng hiệu lực so với "hiện tại" của dữ liệu demo, theo khoảng nửa mở [từ, đến) */
const getValidity = (rule) => {
  if (DEMO_NOW.isBefore(dayjs(rule.HieuLucTu))) {
    return { label: 'Sắp áp dụng', color: 'processing' };
  }
  if (DEMO_NOW.isBefore(dayjs(rule.HieuLucDen))) {
    return { label: 'Đang áp dụng', color: 'success' };
  }
  return { label: 'Hết hiệu lực', color: 'default' };
};

export const PriceRuleTable = ({ rules = [], loading = false, onEdit, onNextPeriod, onDelete }) => {
  const columns = [
    {
      title: 'Mã',
      dataIndex: 'MaQuyTac',
      key: 'MaQuyTac',
      width: 70,
      sorter: (a, b) => a.MaQuyTac - b.MaQuyTac,
      render: (val) => (
        <span style={{ color: COLORS.textSecondary, fontWeight: 500 }}>#{val}</span>
      )
    },
    {
      title: 'Định dạng',
      dataIndex: 'DinhDangChieu',
      key: 'DinhDangChieu',
      width: 100,
      filters: FORMAT_OPTIONS.map((f) => ({ text: f.label, value: f.value })),
      onFilter: (value, record) => record.DinhDangChieu === value,
      render: (val) => (
        <Tag color={FORMAT_COLOR[val]} style={{ margin: 0, fontWeight: 600 }}>
          {val}
        </Tag>
      )
    },
    {
      title: 'Khung giờ',
      dataIndex: 'KhungGio',
      key: 'KhungGio',
      width: 130,
      render: (val) => {
        const slot = TIME_SLOT_OPTIONS.find((t) => t.value === val);
        return (
          <div>
            <div style={{ color: COLORS.text }}>{slot?.label ?? val}</div>
            <div style={{ fontSize: '12px', color: COLORS.textSecondary }}>{slot?.range}</div>
          </div>
        );
      }
    },
    {
      title: 'Loại ghế',
      dataIndex: 'TenLoaiGhe',
      key: 'TenLoaiGhe',
      width: 120
    },
    {
      title: 'Loại vé',
      dataIndex: 'TenLoaiVe',
      key: 'TenLoaiVe',
      width: 170
    },
    {
      title: (
        <Tooltip title="Khoảng nửa mở [từ, đến): gồm mốc đầu, không gồm mốc cuối. Hai khoảng tiếp giáp là hợp lệ (RB15).">
          <span style={{ cursor: 'help', borderBottom: `1px dashed ${COLORS.textSecondary}` }}>
            Hiệu lực
          </span>
        </Tooltip>
      ),
      key: 'HieuLuc',
      width: 230,
      sorter: (a, b) => a.HieuLucTu.localeCompare(b.HieuLucTu),
      render: (_, record) => (
        <div style={{ fontSize: '13px', lineHeight: 1.5 }}>
          <div style={{ color: COLORS.text }}>
            <span style={{ color: COLORS.textSecondary }}>Từ </span>
            {formatDateTimeFull(record.HieuLucTu)}
          </div>
          <div style={{ color: COLORS.text }}>
            <span style={{ color: COLORS.textSecondary }}>Đến </span>
            {formatDateTimeFull(record.HieuLucDen)}
          </div>
        </div>
      )
    },
    {
      title: 'Mức giá',
      dataIndex: 'MucGia',
      key: 'MucGia',
      width: 120,
      align: 'right',
      sorter: (a, b) => a.MucGia - b.MucGia,
      render: (val) => (
        <span style={{ fontWeight: 600, color: COLORS.text }}>{formatCurrency(val)}</span>
      )
    },
    {
      title: 'Tình trạng',
      key: 'TinhTrang',
      width: 130,
      filters: [
        { text: 'Đang áp dụng', value: 'Đang áp dụng' },
        { text: 'Sắp áp dụng', value: 'Sắp áp dụng' },
        { text: 'Hết hiệu lực', value: 'Hết hiệu lực' }
      ],
      onFilter: (value, record) => getValidity(record).label === value,
      render: (_, record) => {
        const v = getValidity(record);
        return (
          <Tag color={v.color} style={{ margin: 0 }}>
            {v.label}
          </Tag>
        );
      }
    },
    {
      title: 'Thao tác',
      key: 'action',
      width: 130,
      align: 'center',
      render: (_, record) => (
        <Space size="small">
          <Tooltip title="Sửa quy tắc giá">
            <Button
              type="text"
              size="small"
              icon={<Pencil size={16} color={COLORS.textSecondary} />}
              onClick={() => onEdit(record)}
            />
          </Tooltip>
          <Tooltip title="Tạo kỳ giá kế tiếp (bắt đầu ngay khi kỳ này kết thúc)">
            <Button
              type="text"
              size="small"
              icon={<CalendarPlus size={16} color={COLORS.info} />}
              onClick={() => onNextPeriod(record)}
            />
          </Tooltip>
          <Tooltip title="Xóa quy tắc giá">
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
      dataSource={rules}
      rowKey="MaQuyTac"
      loading={loading}
      size="middle"
      pagination={{
        pageSize: 10,
        showSizeChanger: false,
        showTotal: (total, range) => (
          <span style={{ color: COLORS.textSecondary, fontSize: '13px' }}>
            Hiển thị {range[0]}–{range[1]} / {total} quy tắc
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

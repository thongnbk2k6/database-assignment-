import React, { useState, useEffect, useCallback } from 'react';
import { Button, Modal, notification } from 'antd';
import { Plus, AlertCircle } from 'lucide-react';
import dayjs from 'dayjs';
import { PageTitle } from '../../components/PageTitle.jsx';
import { PriceRuleFilterBar } from './PriceRuleFilterBar.jsx';
import { PriceRuleTable } from './PriceRuleTable.jsx';
import { PriceRuleFormModal } from './PriceRuleFormModal.jsx';
import { PriceLookupCard } from './PriceLookupCard.jsx';
import { PriceRuleApi } from '../../api/PriceRuleApi.js';
import { LookupApi } from '../../api/LookupApi.js';
import { formatCurrency } from '../../utils/Format.js';
import { COLORS } from '../../Theme.js';

export const PriceRuleManagementPage = () => {
  const [rules, setRules] = useState([]);
  const [seatTypes, setSeatTypes] = useState([]);
  const [ticketTypes, setTicketTypes] = useState([]);
  const [loading, setLoading] = useState(false);
  const [filterParams, setFilterParams] = useState({});
  // Tăng mỗi lần dữ liệu giá đổi để ô tra giá xóa kết quả cũ
  const [dataVersion, setDataVersion] = useState(0);

  const [modalOpen, setModalOpen] = useState(false);
  const [selectedRule, setSelectedRule] = useState(null);
  const [template, setTemplate] = useState(null);

  useEffect(() => {
    LookupApi.getSeatTypes()
      .then(setSeatTypes)
      .catch((err) => console.error('Lỗi tải loại ghế:', err));
    LookupApi.getTicketTypes()
      .then(setTicketTypes)
      .catch((err) => console.error('Lỗi tải loại vé:', err));
  }, []);

  const fetchRules = useCallback(
    (params = filterParams) => {
      setLoading(true);
      PriceRuleApi.getPriceRules(params)
        .then(setRules)
        .catch((err) => {
          notification.error({ message: 'Lỗi tải quy tắc giá', description: err.message });
        })
        .finally(() => setLoading(false));
    },
    [filterParams]
  );

  useEffect(() => {
    fetchRules();
  }, [fetchRules]);

  const handleChanged = () => {
    setDataVersion((v) => v + 1);
    fetchRules();
  };

  const openModal = (rule, tpl) => {
    setSelectedRule(rule);
    setTemplate(tpl);
    setModalOpen(true);
  };

  /** Kỳ kế tiếp: cùng điều kiện, bắt đầu đúng lúc kỳ cũ kết thúc (tiếp giáp, hợp lệ theo RB15), kéo dài 1 năm */
  const handleNextPeriod = (rule) => {
    const start = dayjs(rule.HieuLucDen);
    openModal(null, {
      DinhDangChieu: rule.DinhDangChieu,
      KhungGio: rule.KhungGio,
      MaLoaiGhe: rule.MaLoaiGhe,
      MaLoaiVe: rule.MaLoaiVe,
      HieuLucTu: start.format('YYYY-MM-DD HH:mm:ss'),
      HieuLucDen: start.add(1, 'year').format('YYYY-MM-DD HH:mm:ss'),
      MucGia: rule.MucGia
    });
  };

  const handleDelete = (rule) => {
    Modal.confirm({
      title: 'Xóa quy tắc giá?',
      icon: <AlertCircle size={22} color={COLORS.error} style={{ marginRight: 8 }} />,
      content: (
        <div>
          Xóa quy tắc <strong>#{rule.MaQuyTac}</strong>: {rule.DinhDangChieu} · {rule.TenLoaiGhe} ·{' '}
          {rule.TenLoaiVe} · {formatCurrency(rule.MucGia)}?
          <div style={{ color: COLORS.textSecondary, fontSize: '13px', marginTop: 4 }}>
            Vé đã bán giữ nguyên đơn giá đã lưu. Suất chiếu trong khoảng hiệu lực này sẽ không còn giá cho tổ hợp trên.
          </div>
        </div>
      ),
      okText: 'Xóa quy tắc',
      okType: 'danger',
      cancelText: 'Hủy',
      onOk: async () => {
        try {
          await PriceRuleApi.deletePriceRule(rule.MaQuyTac);
          notification.success({
            message: 'Đã xóa quy tắc giá',
            description: `Đã xóa quy tắc #${rule.MaQuyTac}.`
          });
          handleChanged();
        } catch (err) {
          notification.error({ message: 'Không thể xóa quy tắc giá', description: err.message });
        }
      }
    });
  };

  return (
    <div>
      <PageTitle
        title="Quy tắc giá vé"
        subtitle="Bảng PRICE_RULE · Thêm/Sửa được trigger RB15 kiểm tra chồng lấn hiệu lực · Tra giá gọi fn_GiaVeApDung"
        extra={
          <Button type="primary" icon={<Plus size={16} />} onClick={() => openModal(null, null)} size="large">
            Thêm quy tắc giá
          </Button>
        }
      />

      <PriceRuleFilterBar
        seatTypes={seatTypes}
        ticketTypes={ticketTypes}
        onSearch={(values) => setFilterParams(values)}
        onReset={() => setFilterParams({})}
        loading={loading}
      />

      <PriceRuleTable
        rules={rules}
        loading={loading}
        onEdit={(rule) => openModal(rule, null)}
        onNextPeriod={handleNextPeriod}
        onDelete={handleDelete}
      />

      <PriceLookupCard seatTypes={seatTypes} ticketTypes={ticketTypes} refreshKey={dataVersion} />

      <PriceRuleFormModal
        open={modalOpen}
        rule={selectedRule}
        template={template}
        seatTypes={seatTypes}
        ticketTypes={ticketTypes}
        onClose={() => setModalOpen(false)}
        onSuccess={handleChanged}
      />
    </div>
  );
};

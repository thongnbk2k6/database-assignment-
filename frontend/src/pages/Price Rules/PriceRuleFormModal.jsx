import React, { useEffect, useState } from 'react';
import { Modal, Form, Select, DatePicker, InputNumber, Row, Col, Alert, notification } from 'antd';
import dayjs from 'dayjs';
import { PriceRuleApi } from '../../api/PriceRuleApi.js';
import { FORMAT_OPTIONS, TIME_SLOT_OPTIONS } from '../../utils/Constants.js';
import { formatCurrency } from '../../utils/Format.js';
import { COLORS } from '../../Theme.js';

const DATETIME_FORMAT = 'DD/MM/YYYY HH:mm';

/**
 * Ánh xạ lỗi CSDL sang ô nhập. Không kiểm tra trước ở client các điều kiện
 * mà bảng/trigger đã kiểm tra, để thấy đúng thông báo từ MySQL.
 * @returns {{ field: string, message: string } | null}
 */
function mapPriceRuleError(message = '') {
  const rules = [
    ['chk_price_hieuluc', 'HieuLucDen', 'Hiệu lực đến phải sau hiệu lực từ (CHECK chk_price_hieuluc)'],
    ['chk_price_gia', 'MucGia', 'Mức giá phải lớn hơn 0 (CHECK chk_price_gia)'],
    ['chk_price_dd', 'DinhDangChieu', 'Định dạng phải là 2D, 3D, IMAX hoặc 4DX (CHECK chk_price_dd)'],
    ['chk_price_khung', 'KhungGio', 'Khung giờ phải là SANG, CHIEU hoặc TOI (CHECK chk_price_khung)'],
    ['fk_price_seattype', 'MaLoaiGhe', 'Loại ghế không tồn tại (FK fk_price_seattype)'],
    ['fk_price_tickettype', 'MaLoaiVe', 'Loại vé không tồn tại (FK fk_price_tickettype)']
  ];
  for (const [key, field, text] of rules) {
    if (message.includes(key)) return { field, message: text };
  }
  const nullColumn = message.match(/Column '(\w+)' cannot be null/);
  if (nullColumn) return { field: nullColumn[1], message: `Không được để trống (${nullColumn[1]} NOT NULL)` };
  return null;
}

/**
 * @param {object|null} rule Quy tắc đang sửa (có MaQuyTac) hoặc null khi thêm
 * @param {object|null} template Giá trị điền sẵn khi thêm (vd. tạo kỳ giá kế tiếp)
 */
export const PriceRuleFormModal = ({
  open,
  rule = null,
  template = null,
  seatTypes = [],
  ticketTypes = [],
  onClose,
  onSuccess
}) => {
  const [form] = Form.useForm();
  const [loading, setLoading] = useState(false);
  const [overlap, setOverlap] = useState(null);

  const isEdit = Boolean(rule?.MaQuyTac);

  useEffect(() => {
    if (!open) return;
    setOverlap(null);
    form.resetFields();
    const source = rule || template;
    if (source) {
      form.setFieldsValue({
        DinhDangChieu: source.DinhDangChieu,
        KhungGio: source.KhungGio,
        MaLoaiGhe: source.MaLoaiGhe,
        MaLoaiVe: source.MaLoaiVe,
        HieuLucTu: source.HieuLucTu ? dayjs(source.HieuLucTu) : null,
        HieuLucDen: source.HieuLucDen ? dayjs(source.HieuLucDen) : null,
        MucGia: source.MucGia ?? null
      });
    }
  }, [open, rule, template, form]);

  const handleSubmit = async () => {
    setOverlap(null);
    try {
      const values = await form.validateFields();
      setLoading(true);
      const payload = {
        DinhDangChieu: values.DinhDangChieu,
        KhungGio: values.KhungGio,
        MaLoaiGhe: values.MaLoaiGhe,
        MaLoaiVe: values.MaLoaiVe,
        HieuLucTu: values.HieuLucTu.format('YYYY-MM-DD HH:mm:00'),
        HieuLucDen: values.HieuLucDen.format('YYYY-MM-DD HH:mm:00'),
        MucGia: values.MucGia
      };

      if (isEdit) {
        await PriceRuleApi.updatePriceRule(rule.MaQuyTac, payload);
        notification.success({
          message: 'Đã lưu quy tắc giá',
          description: `Cập nhật quy tắc #${rule.MaQuyTac} thành công.`
        });
      } else {
        const res = await PriceRuleApi.createPriceRule(payload);
        notification.success({
          message: 'Đã thêm quy tắc giá',
          description: `Thêm quy tắc giá thành công (Mã quy tắc = ${res.MaQuyTac}).`
        });
      }
      onSuccess();
      onClose();
    } catch (err) {
      if (err.errorFields) return;

      const message = err.message || 'Lỗi xử lý yêu cầu';
      if (message.startsWith('RB15')) {
        setOverlap({ message, conflicts: err.data?.conflicts || [] });
        return;
      }
      const mapped = mapPriceRuleError(message);
      if (mapped) {
        form.setFields([{ name: mapped.field, errors: [mapped.message] }]);
      } else {
        notification.error({
          message: isEdit ? 'Không thể cập nhật quy tắc giá' : 'Không thể thêm quy tắc giá',
          description: message
        });
      }
    } finally {
      setLoading(false);
    }
  };

  const title = isEdit
    ? `Sửa quy tắc giá #${rule.MaQuyTac}`
    : template
      ? 'Tạo kỳ giá kế tiếp'
      : 'Thêm quy tắc giá';

  return (
    <Modal
      title={
        <div>
          <div style={{ fontSize: '18px', fontWeight: 600 }}>{title}</div>
          <div style={{ fontSize: '12px', color: COLORS.textSecondary, marginTop: '2px', fontWeight: 'normal' }}>
            Trigger RB15 từ chối khoảng hiệu lực chồng lấn với quy tắc cùng định dạng, khung giờ, loại ghế, loại vé
          </div>
        </div>
      }
      open={open}
      onOk={handleSubmit}
      onCancel={onClose}
      okText="Lưu quy tắc"
      cancelText="Hủy"
      confirmLoading={loading}
      width={680}
      destroyOnClose
    >
      {overlap && (
        <Alert
          type="error"
          showIcon
          style={{ marginTop: '16px' }}
          message="Trigger từ chối: khoảng hiệu lực bị chồng lấn"
          description={
            <div style={{ fontSize: '13px' }}>
              <div style={{ fontFamily: 'monospace', marginBottom: overlap.conflicts.length ? 8 : 0 }}>
                {overlap.message}
              </div>
              {overlap.conflicts.length > 0 && (
                <>
                  <div style={{ color: COLORS.textSecondary, marginBottom: 4 }}>
                    Xung đột với:
                  </div>
                  <ul style={{ paddingLeft: 18, margin: 0 }}>
                    {overlap.conflicts.map((c) => (
                      <li key={c.MaQuyTac}>
                        Quy tắc <strong>#{c.MaQuyTac}</strong> · {formatCurrency(c.MucGia)} ·{' '}
                        {dayjs(c.HieuLucTu).format(DATETIME_FORMAT)} → {dayjs(c.HieuLucDen).format(DATETIME_FORMAT)}
                      </li>
                    ))}
                  </ul>
                  <div style={{ color: COLORS.textSecondary, marginTop: 6 }}>
                    Gợi ý: cho kỳ mới bắt đầu đúng lúc kỳ cũ kết thúc (hai khoảng tiếp giáp là hợp lệ).
                  </div>
                </>
              )}
            </div>
          }
        />
      )}

      <Form form={form} layout="vertical" style={{ marginTop: '16px' }}>
        <Row gutter={20}>
          <Col span={12}>
            <Form.Item
              label="Định dạng chiếu"
              name="DinhDangChieu"
              rules={[{ required: true, message: 'Vui lòng chọn định dạng chiếu' }]}
            >
              <Select placeholder="Chọn định dạng" options={FORMAT_OPTIONS} />
            </Form.Item>
          </Col>

          <Col span={12}>
            <Form.Item
              label="Khung giờ"
              name="KhungGio"
              rules={[{ required: true, message: 'Vui lòng chọn khung giờ' }]}
            >
              <Select
                placeholder="Chọn khung giờ"
                options={TIME_SLOT_OPTIONS.map((t) => ({
                  value: t.value,
                  label: `${t.label} (${t.range})`
                }))}
              />
            </Form.Item>
          </Col>

          <Col span={12}>
            <Form.Item
              label="Loại ghế"
              name="MaLoaiGhe"
              rules={[{ required: true, message: 'Vui lòng chọn loại ghế' }]}
            >
              <Select
                placeholder="Chọn loại ghế"
                options={seatTypes.map((s) => ({ value: s.MaLoaiGhe, label: s.TenLoaiGhe }))}
              />
            </Form.Item>
          </Col>

          <Col span={12}>
            <Form.Item
              label="Loại vé"
              name="MaLoaiVe"
              rules={[{ required: true, message: 'Vui lòng chọn loại vé' }]}
            >
              <Select
                placeholder="Chọn loại vé"
                options={ticketTypes.map((t) => ({ value: t.MaLoaiVe, label: t.TenLoaiVe }))}
              />
            </Form.Item>
          </Col>

          <Col span={12}>
            <Form.Item
              label="Hiệu lực từ (gồm mốc này)"
              name="HieuLucTu"
              rules={[{ required: true, message: 'Vui lòng chọn thời điểm bắt đầu hiệu lực' }]}
            >
              <DatePicker
                style={{ width: '100%' }}
                showTime={{ format: 'HH:mm', defaultValue: dayjs('00:00', 'HH:mm') }}
                format={DATETIME_FORMAT}
                placeholder="Chọn thời điểm bắt đầu"
              />
            </Form.Item>
          </Col>

          <Col span={12}>
            <Form.Item
              label="Hiệu lực đến (không gồm mốc này)"
              name="HieuLucDen"
              rules={[{ required: true, message: 'Vui lòng chọn thời điểm kết thúc hiệu lực' }]}
            >
              <DatePicker
                style={{ width: '100%' }}
                showTime={{ format: 'HH:mm', defaultValue: dayjs('00:00', 'HH:mm') }}
                format={DATETIME_FORMAT}
                placeholder="Chọn thời điểm kết thúc"
              />
            </Form.Item>
          </Col>

          <Col span={12}>
            <Form.Item
              label="Mức giá (VNĐ)"
              name="MucGia"
              rules={[{ required: true, message: 'Vui lòng nhập mức giá' }]}
            >
              <InputNumber
                style={{ width: '100%' }}
                placeholder="Ví dụ: 95000"
                step={5000}
                precision={0}
                formatter={(v) => (v === undefined || v === null || v === '' ? '' : `${v}`.replace(/\B(?=(\d{3})+(?!\d))/g, '.'))}
                parser={(v) => v.replace(/\./g, '')}
                addonAfter="đ"
              />
            </Form.Item>
          </Col>
        </Row>
      </Form>
    </Modal>
  );
};

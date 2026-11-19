import React, { useEffect, useState } from 'react';
import {
  Modal,
  Form,
  Input,
  InputNumber,
  DatePicker,
  Select,
  Row,
  Col,
  Spin,
  notification
} from 'antd';
import dayjs from 'dayjs';
import { MovieApi } from '../../api/MovieApi.js';
import { AGE_OPTIONS, STATUS_OPTIONS } from '../../utils/Constants.js';
import { mapMovieErrorMessageToField } from '../../utils/MovieErrorFieldMap.js';

const { TextArea } = Input;

export const MovieFormModal = ({
  open,
  movie = null,
  genres = [],
  onClose,
  onSuccess
}) => {
  const [form] = Form.useForm();
  const [loading, setLoading] = useState(false);
  const [fetching, setFetching] = useState(false);

  const isEdit = Boolean(movie?.MaPhim);

  useEffect(() => {
    if (!open) {
      form.resetFields();
      return;
    }

    if (isEdit) {
      setFetching(true);
      MovieApi.getMovieById(movie.MaPhim)
        .then((detail) => {
          form.setFieldsValue({
            TenPhim: detail.TenPhim,
            ThoiLuong: detail.ThoiLuong,
            NgayKhoiChieu: detail.NgayKhoiChieu ? dayjs(detail.NgayKhoiChieu) : null,
            NgonNgu: detail.NgonNgu,
            DaoDien: detail.DaoDien || '',
            GioiHanDoTuoi: detail.GioiHanDoTuoi || 'P',
            TrangThaiChieu: detail.TrangThaiChieu || 'SAP_CHIEU',
            DsTheLoai: detail.DsTheLoai || [],
            DsDienVien: detail.DsDienVien || [],
            Poster: detail.Poster || '',
            Trailer: detail.Trailer || '',
            NoiDungTomTat: detail.NoiDungTomTat || ''
          });
        })
        .catch((err) => {
          notification.error({
            message: 'Lỗi tải thông tin phim',
            description: err.message
          });
        })
        .finally(() => {
          setFetching(false);
        });
    } else {
      form.resetFields();
      form.setFieldsValue({
        GioiHanDoTuoi: 'P',
        TrangThaiChieu: 'SAP_CHIEU',
        DsTheLoai: [],
        DsDienVien: []
      });
    }
  }, [open, isEdit, movie, form]);

  const handleSubmit = async () => {
    try {
      const values = await form.validateFields();
      setLoading(true);

      const payload = {
        TenPhim: values.TenPhim?.trim(),
        ThoiLuong: values.ThoiLuong,
        NgayKhoiChieu: values.NgayKhoiChieu ? values.NgayKhoiChieu.format('YYYY-MM-DD') : null,
        NgonNgu: values.NgonNgu?.trim(),
        NoiDungTomTat: values.NoiDungTomTat?.trim() || null,
        Trailer: values.Trailer?.trim() || null,
        Poster: values.Poster?.trim() || null,
        GioiHanDoTuoi: values.GioiHanDoTuoi,
        TrangThaiChieu: values.TrangThaiChieu,
        DaoDien: values.DaoDien?.trim() || null,
        DsTheLoai: values.DsTheLoai || [],
        DsDienVien: values.DsDienVien || []
      };

      if (isEdit) {
        await MovieApi.updateMovie(movie.MaPhim, payload);
        notification.success({
          message: 'Đã lưu phim',
          description: `Cập nhật phim “${payload.TenPhim}” (#${movie.MaPhim}) thành công.`
        });
      } else {
        const res = await MovieApi.createMovie(payload);
        notification.success({
          message: 'Đã lưu phim',
          description: `Thêm phim “${payload.TenPhim}” thành công (Mã phim = ${res.MaPhim}).`
        });
      }

      onSuccess();
      onClose();
    } catch (err) {
      if (err.errorFields) {
        return;
      }

      const errorMessage = err.message || 'Lỗi xử lý yêu cầu';
      const targetField = mapMovieErrorMessageToField(errorMessage);

      if (targetField) {
        form.setFields([
          {
            name: targetField,
            errors: [errorMessage]
          }
        ]);
      } else {
        notification.error({
          message: isEdit ? 'Không thể cập nhật phim' : 'Không thể thêm phim',
          description: errorMessage
        });
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <Modal
      title={
        <div>
          <div style={{ fontSize: '18px', fontWeight: 600 }}>
            {isEdit ? `Sửa phim #${movie.MaPhim}` : 'Thêm phim mới'}
          </div>
          <div style={{ fontSize: '12px', color: '#A3A3A3', marginTop: '2px', fontWeight: 'normal' }}>
            Các trường có dấu (*) là bắt buộc
          </div>
        </div>
      }
      open={open}
      onOk={handleSubmit}
      onCancel={onClose}
      okText="Lưu phim"
      cancelText="Hủy"
      confirmLoading={loading}
      width={760}
      destroyOnClose
    >
      <Spin spinning={fetching}>
        <Form form={form} layout="vertical" style={{ marginTop: '16px' }}>
          <Row gutter={20}>
            <Col span={24}>
              <Form.Item
                label="Tên phim"
                required
                name="TenPhim"
                rules={[
                  {
                    validator: (_, value) => {
                      if (!value || !value.trim()) {
                        return Promise.reject(new Error('Tên phim không được để trống'));
                      }
                      if (value.trim().length > 200) {
                        return Promise.reject(new Error('Tên phim tối đa 200 ký tự'));
                      }
                      return Promise.resolve();
                    }
                  }
                ]}
              >
                <Input placeholder="Nhập tên phim" maxLength={200} showCount />
              </Form.Item>
            </Col>

            <Col span={12}>
              <Form.Item
                label="Thời lượng (phút)"
                required
                name="ThoiLuong"
                rules={[
                  {
                    validator: (_, value) => {
                      if (value === undefined || value === null || value <= 0) {
                        return Promise.reject(new Error('Thời lượng phim phải lớn hơn 0'));
                      }
                      return Promise.resolve();
                    }
                  }
                ]}
              >
                <InputNumber
                  style={{ width: '100%' }}
                  placeholder="Ví dụ: 120"
                  min={1}
                  max={999}
                />
              </Form.Item>
            </Col>

            <Col span={12}>
              <Form.Item
                label="Ngày khởi chiếu"
                name="NgayKhoiChieu"
                rules={[{ required: true, message: 'Ngày khởi chiếu không được để trống' }]}
              >
                <DatePicker style={{ width: '100%' }} format="DD/MM/YYYY" placeholder="Chọn ngày khởi chiếu" />
              </Form.Item>
            </Col>

            <Col span={12}>
              <Form.Item
                label="Ngôn ngữ"
                required
                name="NgonNgu"
                rules={[
                  {
                    validator: (_, value) => {
                      if (!value || !value.trim()) {
                        return Promise.reject(new Error('Ngôn ngữ không được để trống'));
                      }
                      if (value.trim().length > 50) {
                        return Promise.reject(new Error('Ngôn ngữ tối đa 50 ký tự'));
                      }
                      return Promise.resolve();
                    }
                  }
                ]}
              >
                <Input placeholder="Ví dụ: Tiếng Việt, Tiếng Anh phụ đề..." maxLength={50} />
              </Form.Item>
            </Col>

            <Col span={12}>
              <Form.Item
                label="Đạo diễn"
                name="DaoDien"
                rules={[{ max: 100, message: 'Tên đạo diễn tối đa 100 ký tự' }]}
              >
                <Input placeholder="Ví dụ: Christopher Nolan" maxLength={100} />
              </Form.Item>
            </Col>

            <Col span={12}>
              <Form.Item
                label="Giới hạn độ tuổi"
                name="GioiHanDoTuoi"
                rules={[{ required: true, message: 'Vui lòng chọn giới hạn độ tuổi' }]}
              >
                <Select options={AGE_OPTIONS} />
              </Form.Item>
            </Col>

            <Col span={12}>
              <Form.Item
                label="Trạng thái chiếu"
                name="TrangThaiChieu"
                rules={[{ required: true, message: 'Vui lòng chọn trạng thái chiếu' }]}
              >
                <Select
                  options={STATUS_OPTIONS.map((s) => ({
                    value: s.value,
                    label: s.label
                  }))}
                />
              </Form.Item>
            </Col>

            <Col span={24}>
              <Form.Item
                label="Thể loại"
                required
                name="DsTheLoai"
                rules={[
                  {
                    validator: (_, value) => {
                      if (!value || value.length === 0) {
                        return Promise.reject(new Error('Phim phải thuộc ít nhất một thể loại'));
                      }
                      return Promise.resolve();
                    }
                  }
                ]}
              >
                <Select
                  mode="multiple"
                  placeholder="Chọn một hoặc nhiều thể loại"
                  options={genres.map((g) => ({
                    value: g.MaTheLoai,
                    label: g.TenTheLoai
                  }))}
                />
              </Form.Item>
            </Col>

            <Col span={24}>
              <Form.Item
                label="Diễn viên"
                name="DsDienVien"
                rules={[
                  {
                    validator: (_, list) => {
                      if (list && list.some((name) => name && name.trim().length > 100)) {
                        return Promise.reject(new Error('Tên diễn viên dài quá 100 ký tự'));
                      }
                      return Promise.resolve();
                    }
                  }
                ]}
              >
                <Select
                  mode="tags"
                  placeholder="Nhập tên diễn viên và nhấn Enter (hoặc dấu phẩy)"
                  tokenSeparators={[',']}
                />
              </Form.Item>
            </Col>

            <Col span={12}>
              <Form.Item
                label="Poster URL"
                name="Poster"
                rules={[
                  { max: 255, message: 'Đường dẫn tối đa 255 ký tự' },
                  {
                    pattern: /^(https?:\/\/.*)?$/,
                    message: 'URL không hợp lệ'
                  }
                ]}
              >
                <Input placeholder="https://example.com/poster.jpg" maxLength={255} />
              </Form.Item>
            </Col>

            <Col span={12}>
              <Form.Item
                label="Trailer URL"
                name="Trailer"
                rules={[
                  { max: 255, message: 'Đường dẫn tối đa 255 ký tự' },
                  {
                    pattern: /^(https?:\/\/.*)?$/,
                    message: 'URL không hợp lệ'
                  }
                ]}
              >
                <Input placeholder="https://youtube.com/watch?v=..." maxLength={255} />
              </Form.Item>
            </Col>

            <Col span={24}>
              <Form.Item label="Tóm tắt nội dung" name="NoiDungTomTat">
                <TextArea
                  rows={3}
                  placeholder="Nhập nội dung tóm tắt phim..."
                  showCount
                  maxLength={1000}
                />
              </Form.Item>
            </Col>
          </Row>
        </Form>
      </Spin>
    </Modal>
  );
};

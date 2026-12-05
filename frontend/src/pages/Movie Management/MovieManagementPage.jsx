import React, { useState, useEffect, useCallback } from 'react';
import { Button, Modal, notification } from 'antd';
import { Plus, AlertCircle } from 'lucide-react';
import { PageTitle } from '../../components/PageTitle.jsx';
import { MovieFilterBar } from './MovieFilterBar.jsx';
import { MovieTable } from './MovieTable.jsx';
import { MovieFormModal } from './MovieFormModal.jsx';
import { MovieApi } from '../../api/MovieApi.js';
import { LookupApi } from '../../api/LookupApi.js';
import { COLORS } from '../../Theme.js';

export const MovieManagementPage = () => {
  const [movies, setMovies] = useState([]);
  const [genres, setGenres] = useState([]);
  const [cinemas, setCinemas] = useState([]);
  const [loading, setLoading] = useState(false);
  const [filterParams, setFilterParams] = useState({});

  const [modalOpen, setModalOpen] = useState(false);
  const [selectedMovie, setSelectedMovie] = useState(null);

  useEffect(() => {
    LookupApi.getGenres()
      .then(setGenres)
      .catch((err) => console.error('Lỗi tải thể loại:', err));

    LookupApi.getCinemas()
      .then(setCinemas)
      .catch((err) => console.error('Lỗi tải cụm rạp:', err));
  }, []);

  const fetchMovies = useCallback(
    (params = filterParams) => {
      setLoading(true);
      MovieApi.searchMovies(params)
        .then((data) => {
          setMovies(data);
        })
        .catch((err) => {
          notification.error({
            message: 'Lỗi tải danh sách phim',
            description: err.message
          });
        })
        .finally(() => {
          setLoading(false);
        });
    },
    [filterParams]
  );

  useEffect(() => {
    fetchMovies();
  }, [fetchMovies]);

  const handleSearch = (values) => {
    setFilterParams(values);
    fetchMovies(values);
  };

  const handleReset = () => {
    setFilterParams({});
    fetchMovies({});
  };

  const handleOpenAdd = () => {
    setSelectedMovie(null);
    setModalOpen(true);
  };

  const handleOpenEdit = (movie) => {
    setSelectedMovie(movie);
    setModalOpen(true);
  };

  const handleDelete = (movie) => {
    Modal.confirm({
      title: 'Xóa phim?',
      icon: <AlertCircle size={22} color={COLORS.error} style={{ marginRight: 8 }} />,
      content: (
        <div>
          Bạn có chắc chắn muốn xóa phim <strong>“{movie.TenPhim}”</strong> (#{movie.MaPhim})?
          <div style={{ color: COLORS.textSecondary, fontSize: '13px', marginTop: 4 }}>
            Hành động này không thể hoàn tác nếu phim chưa phát sinh dữ liệu suất chiếu hoặc đánh giá.
          </div>
        </div>
      ),
      okText: 'Xóa phim',
      okType: 'danger',
      cancelText: 'Hủy',
      onOk: async () => {
        try {
          await MovieApi.deleteMovie(movie.MaPhim);
          notification.success({
            message: 'Đã xóa phim',
            description: `Đã xóa thành công phim “${movie.TenPhim}” (#{movie.MaPhim}).`
          });
          fetchMovies();
        } catch (err) {
          notification.error({
            message: 'Không thể xóa phim',
            description: err.message,
            placement: 'top'
          });
        }
      }
    });
  };

  return (
    <div>
      <PageTitle
        title="Quản lý phim"
        subtitle="Danh sách lấy từ sp_SearchMovies · Thêm/Sửa/Xóa gọi sp_ThemPhim, sp_SuaPhim, sp_XoaPhim"
        extra={
          <Button
            type="primary"
            icon={<Plus size={16} />}
            onClick={handleOpenAdd}
            size="large"
          >
            Thêm phim mới
          </Button>
        }
      />

      <MovieFilterBar
        genres={genres}
        cinemas={cinemas}
        onSearch={handleSearch}
        onReset={handleReset}
        loading={loading}
      />

      <MovieTable
        movies={movies}
        loading={loading}
        onEdit={handleOpenEdit}
        onDelete={handleDelete}
      />

      <MovieFormModal
        open={modalOpen}
        movie={selectedMovie}
        genres={genres}
        onClose={() => setModalOpen(false)}
        onSuccess={() => fetchMovies()}
      />
    </div>
  );
};

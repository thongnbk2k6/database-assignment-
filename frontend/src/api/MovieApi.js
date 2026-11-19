import HttpClient from './HttpClient.js';

export const MovieApi = {
  getMovieOptions() {
    return HttpClient.get('/movies/options');
  },
  searchMovies(params) {
    return HttpClient.get('/movies', { params });
  },
  getMovieById(id) {
    return HttpClient.get(`/movies/${id}`);
  },
  createMovie(data) {
    return HttpClient.post('/movies', data);
  },
  updateMovie(id, data) {
    return HttpClient.put(`/movies/${id}`, data);
  },
  deleteMovie(id) {
    return HttpClient.delete(`/movies/${id}`);
  }
};

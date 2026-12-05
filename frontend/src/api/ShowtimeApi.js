import HttpClient from './HttpClient.js';

export const ShowtimeApi = {
  getShowtimes(params) {
    return HttpClient.get('/showtimes', { params });
  },
  getShowtimeDetail(id, at) {
    return HttpClient.get(`/showtimes/${id}/detail`, {
      params: at ? { at } : undefined
    });
  }
};

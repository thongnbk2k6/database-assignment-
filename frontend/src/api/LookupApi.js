import HttpClient from './HttpClient.js';

export const LookupApi = {
  getGenres() {
    return HttpClient.get('/genres');
  },
  getCinemas() {
    return HttpClient.get('/cinemas');
  },
  getSeatTypes() {
    return HttpClient.get('/seat-types');
  },
  getTicketTypes() {
    return HttpClient.get('/ticket-types');
  }
};

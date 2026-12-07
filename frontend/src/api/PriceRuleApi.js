import HttpClient from './HttpClient.js';

export const PriceRuleApi = {
  getPriceRules(params) {
    return HttpClient.get('/price-rules', { params });
  },
  createPriceRule(data) {
    return HttpClient.post('/price-rules', data);
  },
  updatePriceRule(id, data) {
    return HttpClient.put(`/price-rules/${id}`, data);
  },
  deletePriceRule(id) {
    return HttpClient.delete(`/price-rules/${id}`);
  },
  getShowtimeOptions() {
    return HttpClient.get('/price-rules/showtime-options');
  },
  lookupPrice(params) {
    return HttpClient.get('/price-rules/lookup', { params });
  }
};

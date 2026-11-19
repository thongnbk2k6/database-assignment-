import HttpClient from './HttpClient.js';

export const StatisticsApi = {
  getOccupancyStatistics(params) {
    return HttpClient.get('/statistics/occupancy', { params });
  }
};

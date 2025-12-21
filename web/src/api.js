import axios from 'axios';

const apiBase = import.meta.env.VITE_API_URL || 'http://localhost:3000/api';
const api = axios.create({
  baseURL: apiBase
});

let token = localStorage.getItem('token') || '';

api.interceptors.request.use((config) => {
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  return config;
});

export const setToken = (newToken) => {
  token = newToken;
  if (newToken) localStorage.setItem('token', newToken);
  else localStorage.removeItem('token');
};

export const login = (login, password) => api.post('/auth/login', { login, password });
export const fetchMe = () => api.get('/auth/me');
export const fetchDevices = (params = {}) => api.get('/devices', { params });
export const createCommand = (deviceId, payload) => api.post(`/devices/${deviceId}/commands`, payload);
export const fetchCommands = (deviceId, params = {}) => api.get(`/devices/${deviceId}/commands`, { params });
export const fetchMeasurements = (deviceId, params = {}) =>
  api.get(`/devices/${deviceId}/measurements`, { params });
export const createDevice = (payload) => api.post('/devices', payload);
export const createUser = (payload) => api.post('/auth/register', payload);
export const createCommandType = (payload) => api.post('/types/command-types', payload);
export const createMeasurementType = (payload) => api.post('/types/measurement-types', payload);
export const fetchUsers = () => api.get('/users');
export const fetchCommandTypes = () => api.get('/types/command-types');
export const fetchMeasurementTypes = () => api.get('/types/measurement-types');
export const fetchDeviceTags = (deviceId) => api.get(`/devices/${deviceId}/tags`);
export const addDeviceTag = (deviceId, payload) => api.post(`/devices/${deviceId}/tags`, payload);
export const fetchConfigs = (deviceId) => api.get(`/devices/${deviceId}/configs`);
export const createConfig = (deviceId, payload) => api.post(`/devices/${deviceId}/configs`, payload);
export const fetchVisuals = (deviceId) => api.get(`/devices/${deviceId}/visuals`);
export const createVisual = (deviceId, payload) => api.post(`/devices/${deviceId}/visuals`, payload);
export const fetchAuditLog = (params = {}) => api.get('/audit', { params });

export default api;

import axios from 'axios';

const API_BASE_URL = process.env.REACT_APP_API_URL ||
  (process.env.NODE_ENV === 'production' ? window.location.origin : 'http://localhost:8080');

// Clave compartida con el backend (header X-Api-Key).
// En produccion definir REACT_APP_API_KEY en el .env del build.
const API_KEY = process.env.REACT_APP_API_KEY || 'dyslexia-dev-key';

const TOKEN_KEY = 'admin_token';

const api = axios.create({
  baseURL: API_BASE_URL,
  headers: {
    'Content-Type': 'application/json',
    'X-Api-Key': API_KEY,
  },
});

// Adjuntar el token de administrador (si hay sesión iniciada).
api.interceptors.request.use((config) => {
  const token = sessionStorage.getItem(TOKEN_KEY);
  if (token) {
    config.headers.Authorization = `Bearer ${token}`;
  }
  return config;
});

// Sesión expirada o token inválido: volver al login.
api.interceptors.response.use(
  (response) => response,
  (error) => {
    const status = error.response?.status;
    const isLoginCall = error.config?.url?.includes('/api/admin/login');
    if (status === 401 && !isLoginCall) {
      sessionStorage.removeItem(TOKEN_KEY);
      if (window.location.pathname !== '/login') {
        window.location.href = '/login';
      }
    }
    return Promise.reject(error);
  }
);

export const authService = {
  isAuthenticated: () => Boolean(sessionStorage.getItem(TOKEN_KEY)),

  login: async (username, password) => {
    const response = await api.post('/api/admin/login', { username, password });
    sessionStorage.setItem(TOKEN_KEY, response.data.data.token);
    return response.data;
  },

  logout: () => {
    sessionStorage.removeItem(TOKEN_KEY);
  },
};

export const apiService = {
  // Obtener todos los usuarios
  getUsers: async () => {
    const response = await api.get('/api/users');
    return response.data;
  },

  // Obtener usuario por ID
  getUserById: async (userId) => {
    const response = await api.get(`/api/users/${userId}`);
    return response.data;
  },

  // Obtener todos los niños
  getChildren: async () => {
    const response = await api.get('/api/children');
    return response.data;
  },

  // Obtener niño por ID
  getChildById: async (childId) => {
    const response = await api.get(`/api/children/${childId}`);
    return response.data;
  },

  // Obtener todos los resultados
  getAllResults: async () => {
    const response = await api.get('/api/results');
    return response.data;
  },

  // Obtener resultados por usuario
  getResultsByUser: async (userId) => {
    const response = await api.get(`/api/results/user/${userId}`);
    return response.data;
  },

  // Obtener estadísticas generales
  getStatistics: async () => {
    const response = await api.get('/api/statistics');
    return response.data;
  },

  // Obtener información del modelo
  getModelInfo: async () => {
    const response = await api.get('/api/model/info');
    return response.data;
  },
};

export default api;

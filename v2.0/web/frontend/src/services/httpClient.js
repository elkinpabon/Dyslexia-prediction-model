import axios from 'axios';

export function createApiClient() {
  return axios.create({
    baseURL: process.env.REACT_APP_API_URL ||
      (process.env.NODE_ENV === 'production' ? window.location.origin : 'http://localhost:8080'),
    timeout: 40000,
    headers: {
      'Content-Type': 'application/json',
      'X-Api-Key': process.env.REACT_APP_API_KEY || 'dyslexia-dev-key',
    },
  });
}

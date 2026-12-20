import { createApiClient } from '../../services/httpClient';

const sessionKey = 'learning_account_session';
const client = createApiClient();
const saved = () => {
  try { return JSON.parse(sessionStorage.getItem(sessionKey)); }
  catch (_) { return null; }
};
const store = session => sessionStorage.setItem(sessionKey, JSON.stringify(session));
let refresh;

async function call(method, path, data) {
  let session = saved();
  if (!session) throw new Error('Inicia sesión con tu cuenta de adulto.');
  if (Date.parse(session.access_expires_at) - Date.now() < 10000) {
    const initial = session;
    refresh ??= client.post('/api/auth/refresh', { refresh_token: initial.refresh_token })
      .then(({ data: payload }) => {
        if (saved()?.refresh_token !== initial.refresh_token) throw new Error('La sesión cambió.');
        store(payload.data);
        return payload.data;
      })
      .finally(() => { refresh = undefined; });
    session = await refresh;
  }
  const response = await client.request({
    method, url: `/api${path}`, data, headers: { Authorization: `Bearer ${session.access_token}` },
  });
  return response.data.data;
}

export const adultAuth = {
  isAuthenticated: () => Boolean(saved()),
  async login(username, password) {
    const response = await client.post('/api/auth/login', { username, password });
    store(response.data.data);
  },
  async logout() {
    try {
      if (saved()) await call('POST', '/auth/logout');
    } finally {
      sessionStorage.removeItem(sessionKey);
    }
  },
  clear: () => sessionStorage.removeItem(sessionKey),
};

export const learningApi = {
  dashboard: () => call('GET', '/learning/dashboard'),
  enableTeacher: () => call('PUT', '/learning/role', { is_teacher: true }),
  classroom: name => call('POST', '/learning/classrooms', { name }),
  profile: profile => call('POST', '/mobile/children', profile),
  enroll: (id, classroom) => call('PUT', `/learning/students/${id}/classroom`, { classroom_id: classroom }),
  assign: (id, activity, clientId) =>
    call('POST', `/learning/students/${id}/assignments`, { activity, client_id: clientId }),
  code: id => call('POST', `/learning/assignments/${id}/code`),
  cancel: id => call('DELETE', `/learning/assignments/${id}`),
  evaluate: id => call('POST', `/learning/assignments/${id}/evaluate`),
  history: id => call('GET', `/learning/students/${id}/history`),
};

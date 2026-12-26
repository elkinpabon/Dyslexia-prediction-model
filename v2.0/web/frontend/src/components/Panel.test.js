import React from 'react';
import { createRoot } from 'react-dom/client';
import { act as legacyAct } from 'react-dom/test-utils';
import { MemoryRouter } from 'react-router-dom';
import { ThemeProvider } from '@mui/material';
import Results from './Results';
import Users from './Users';
import Login from './Login';
import Dashboard from './Dashboard';
import theme from '../theme';
import { apiService, authService } from '../services/api';

jest.mock('../services/api', () => ({
  apiService: { getStatistics: jest.fn(), getAllResults: jest.fn(), getUsers: jest.fn(), getChildren: jest.fn(), getResultsByUser: jest.fn() },
  authService: { login: jest.fn() },
}));

const act = React.act || legacyAct;
let host;
let root;
beforeEach(() => {
  global.IS_REACT_ACT_ENVIRONMENT = true;
  jest.clearAllMocks();
  host = document.createElement('div'); document.body.appendChild(host);
  root = createRoot(host);
});
afterEach(async () => {
  await act(async () => { root.unmount(); });
  host.remove();
});

async function render(component) {
  await act(async () => { root.render(<ThemeProvider theme={theme}><MemoryRouter future={{ v7_startTransition: true, v7_relativeSplatPath: true }}>{component}</MemoryRouter></ThemeProvider>); });
}
async function click(element) {
  expect(element).toBeTruthy();
  await act(async () => { element.dispatchEvent(new MouseEvent('click', { bubbles: true })); });
}
async function type(input, value) {
  await act(async () => {
    Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(input, value);
    input.dispatchEvent(new Event('input', { bubbles: true }));
  });
}

test('resultados: paginación, búsqueda, detalle y estado vacío', async () => {
  apiService.getAllResults.mockResolvedValue({ data: Array.from({ length: 12 }, (_, i) => ({ id: i, userName: `Tutor ${i}`, activity_name: 'Cribado', timestamp: `2026-10-${String(i + 1).padStart(2, '0')}T10:00:00`, result: i % 2 ? 'SÍ' : 'NO', probability: 20 + i, risk_level: 'Bajo', duration_seconds: 90, details: { rounds: 32 } })) });
  await render(<Results />);
  expect(host.querySelectorAll('tbody tr')).toHaveLength(10);
  await click(host.querySelector('[aria-label="Página siguiente"]'));
  expect(host.querySelectorAll('tbody tr')).toHaveLength(2);
  await type(host.querySelector('input'), 'Tutor 11');
  expect(host.querySelectorAll('tbody tr')).toHaveLength(1);
  await click(host.querySelector('[aria-label="Ver evaluación de Tutor 11"]'));
  expect(document.body.textContent).toContain('Detalle de la evaluación');
  expect(document.body.textContent).toContain('1 min 30 s');
  await click(Array.from(document.querySelectorAll('button')).find(button => button.textContent === 'Cerrar'));
  await type(host.querySelector('input'), 'no-existe');
  expect(host.textContent).toContain('No hay resultados con estos filtros');
});

test('usuarios: tutores únicos, búsqueda e historial del niño', async () => {
  apiService.getUsers.mockResolvedValue({ data: [{ id: 't1', name: 'Ana' }] });
  apiService.getChildren.mockResolvedValue({ data: [{ id: 'c1', user_id: 't1', name: 'Carlos', age: 9 }, { id: 'c2', user_id: 't1', name: 'Lucía', age: 8 }] });
  apiService.getAllResults.mockResolvedValue({ data: [{ id: 'r1', child_id: 'c1', activity_name: 'Test de Carlos', probability: 42, risk_level: 'Medio' }, { id: 'r2', child_id: 'c2', activity_name: 'Test de Lucía', probability: 20, risk_level: 'Bajo' }] });
  await render(<Users />);
  expect(host.querySelectorAll('tbody tr')).toHaveLength(2);
  await type(host.querySelector('input'), 'Carlos');
  expect(host.querySelectorAll('tbody tr')).toHaveLength(1);
  await click(host.querySelector('[aria-label="Ver historial de Carlos"]'));
  const dialog = document.querySelector('[role="dialog"]');
  expect(dialog.textContent).toContain('Test de Carlos');
  expect(dialog.textContent).not.toContain('Test de Lucía');
  expect(dialog.textContent).toContain('Medio');
});

test('resultados: combina filtros de alerta y riesgo, y ordena por probabilidad', async () => {
  apiService.getAllResults.mockResolvedValue({ data: [
    { id: 'r1', userName: 'Ana', result: 'SÍ', risk_level: 'Medio', probability: 45 },
    { id: 'r2', userName: 'Luis', result: 'SÍ', risk_level: 'Alto', probability: 80 },
    { id: 'r3', userName: 'Eva', result: 'NO', risk_level: 'Bajo', probability: 10 },
    { id: 'r4', userName: 'Iván', result: 'NO', risk_level: 'No concluyente', probability: 1.7 },
  ] });
  await render(<Results />);
  await click(Array.from(host.querySelectorAll('[role="button"]')).find(element => element.textContent === 'Probabilidad'));
  expect(host.querySelector('tbody tr').textContent).toContain('Luis');
  await act(async () => { host.querySelectorAll('[role="combobox"]')[0].dispatchEvent(new MouseEvent('mousedown', { bubbles: true, button: 0 })); });
  await click(Array.from(document.querySelectorAll('[role="option"]')).find(element => element.textContent === 'Con alerta (SÍ)'));
  expect(host.querySelectorAll('tbody tr')).toHaveLength(2);
  await act(async () => { host.querySelectorAll('[role="combobox"]')[1].dispatchEvent(new MouseEvent('mousedown', { bubbles: true, button: 0 })); });
  await click(Array.from(document.querySelectorAll('[role="option"]')).find(element => element.textContent === 'Alto'));
  expect(host.querySelectorAll('tbody tr')).toHaveLength(1);
  expect(host.querySelector('tbody tr').textContent).toContain('Luis');
  await click(Array.from(host.querySelectorAll('button')).find(element => element.textContent === 'Limpiar'));
  expect(host.querySelectorAll('tbody tr')).toHaveLength(4);
  await act(async () => { host.querySelectorAll('[role="combobox"]')[0].dispatchEvent(new MouseEvent('mousedown', { bubbles: true, button: 0 })); });
  await click(Array.from(document.querySelectorAll('[role="option"]')).find(element => element.textContent === 'Sin alerta (NO)'));
  expect(host.querySelectorAll('tbody tr')).toHaveLength(1);
  expect(host.querySelector('tbody tr').textContent).toContain('Eva');
});

test('resultados: error visible y recuperación mediante reintento', async () => {
  apiService.getAllResults.mockRejectedValueOnce(new Error('offline')).mockResolvedValueOnce({ data: [] });
  await render(<Results />);
  expect(host.querySelector('[role="alert"]').textContent).toContain('No se pudieron cargar');
  await click(Array.from(host.querySelectorAll('button')).find(button => button.textContent === 'Reintentar'));
  expect(host.querySelector('[role="alert"]')).toBeNull();
  expect(host.textContent).toContain('Aún no hay evaluaciones');
});

test('resumen: distingue el total global de los niveles en la consulta', async () => {
  apiService.getStatistics.mockResolvedValue({ data: { total_tests: 12, positive_tests: 3, negative_tests: 9 } });
  apiService.getAllResults.mockResolvedValue({ data: [{ id: 1, risk_level: 'No concluyente' }] });
  await render(<Dashboard />);
  expect(host.textContent).toContain('25.0%');
  expect(host.querySelector('tbody').textContent).toContain('No concluyente');
  expect(host.querySelector('a').getAttribute('href')).toBe('/results');
});

test('login: alterna contraseña y conserva el envío de credenciales', async () => {
  authService.login.mockRejectedValue({ response: { data: { message: 'Credenciales inválidas' } } });
  await render(<Login />);
  const inputs = host.querySelectorAll('input');
  await type(inputs[0], 'admin');
  await type(inputs[1], 'una-clave');
  await click(host.querySelector('[aria-label="Mostrar contraseña"]'));
  expect(inputs[1].type).toBe('text');
  await act(async () => { host.querySelector('form').dispatchEvent(new Event('submit', { bubbles: true, cancelable: true })); });
  expect(authService.login).toHaveBeenCalledWith('admin', 'una-clave');
  expect(host.querySelector('[role="alert"]').textContent).toContain('Credenciales inválidas');
  expect(document.activeElement).toBe(host.querySelector('[role="alert"]'));
});

test('login: valida campos vacíos antes de contactar al servidor', async () => {
  await render(<Login />);
  await act(async () => { host.querySelector('form').dispatchEvent(new Event('submit', { bubbles: true, cancelable: true })); });
  expect(authService.login).not.toHaveBeenCalled();
  expect(host.textContent).toContain('Ingresa tu nombre de usuario.');
  expect(host.textContent).toContain('Ingresa tu contraseña.');
  expect(document.activeElement).toBe(host.querySelector('input[name="username"]'));
});

test('login: bloquea envíos duplicados y comunica el estado de carga', async () => {
  let rejectLogin;
  authService.login.mockImplementation(() => new Promise((_, reject) => { rejectLogin = reject; }));
  await render(<Login />);
  await type(host.querySelector('input[name="username"]'), ' admin ');
  await type(host.querySelector('input[name="password"]'), 'clave');
  await act(async () => {
    host.querySelector('form').dispatchEvent(new Event('submit', { bubbles: true, cancelable: true }));
    host.querySelector('form').dispatchEvent(new Event('submit', { bubbles: true, cancelable: true }));
  });
  expect(authService.login).toHaveBeenCalledTimes(1);
  expect(authService.login).toHaveBeenCalledWith('admin', 'clave');
  expect(host.querySelector('button[type="submit"]').disabled).toBe(true);
  expect(host.querySelector('[role="status"]').textContent).toContain('Iniciando sesión');
  await act(async () => { rejectLogin(new Error('offline')); });
  expect(host.querySelector('button[type="submit"]').disabled).toBe(false);
  expect(host.querySelector('input[name="password"]').value).toBe('clave');
  expect(host.querySelector('[role="alert"]').textContent).toContain('No pudimos conectar');
});

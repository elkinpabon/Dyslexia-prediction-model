import React from 'react';
import { createRoot } from 'react-dom/client';
import { act as legacyAct } from 'react-dom/test-utils';
import { MemoryRouter } from 'react-router-dom';
import { ThemeProvider } from '@mui/material';
import LearningDashboard from './LearningDashboard';
import { learningApi } from './learningApi';
import theme from '../../theme';

jest.mock('./learningApi', () => ({
  learningApi: { dashboard: jest.fn(), code: jest.fn() },
  adultAuth: { clear: jest.fn() },
}));

const student = (name, status, id, room) => ({
  id, name, classroom_id: room,
  assignment: {
    id, activity: 'screening_test', activity_name: 'Prueba de cribado', status, expected_rounds: 32, completed_rounds: 12,
  },
});

const act = React.act || legacyAct;
let host;
let root;
beforeEach(() => {
  global.IS_REACT_ACT_ENVIRONMENT = true;
  host = document.createElement('div');
  document.body.appendChild(host);
  root = createRoot(host);
  jest.clearAllMocks();
  learningApi.dashboard.mockResolvedValue({
    is_teacher: true, classrooms: [{ id: 'room', name: 'Lectura' }], activities: [],
    students: [student('Ana', 'in_progress', 'one', 'room'), student('Leo', 'stale', 'two', null)],
  });
});
afterEach(async () => {
  await act(async () => root.unmount());
  host.remove();
});

const open = () => act(async () => root.render(
  <MemoryRouter future={{ v7_startTransition: true, v7_relativeSplatPath: true }}>
    <ThemeProvider theme={theme}><LearningDashboard /></ThemeProvider>
  </MemoryRouter>,
));
const buttonIn = (node, label) => Array.from(node.querySelectorAll('button')).find(item => item.textContent === label);
const dialogText = () => document.querySelector('[role="dialog"]').textContent;

test('muestra el avance, filtra por estado y avisa antes de retomar una actividad en curso', async () => {
  learningApi.code.mockResolvedValue({ code: '0038', expires_at: '2026-12-21T10:00:00Z' });
  await open();
  const ana = host.querySelector('tbody tr');
  expect(ana.textContent).toContain('Ana');
  expect(ana.textContent).toContain('En curso');
  expect(ana.textContent).toContain('12 de 32 tareas');
  await act(async () => host.querySelectorAll('[role="combobox"]')[1].dispatchEvent(
    new MouseEvent('mousedown', { bubbles: true, button: 0 }),
  ));
  const option = Array.from(document.querySelectorAll('[role="option"]')).find(item => item.textContent === 'En curso');
  await act(async () => option.click());
  expect(host.textContent).not.toContain('Leo');
  await act(async () => buttonIn(ana, 'Retomar').click());
  // Ana envió avance hace poco: primero se avisa de que el código cierra la otra sesión.
  expect(dialogText()).toContain('¿Sigue en la actividad?');
  expect(learningApi.code).not.toHaveBeenCalled();
  await act(async () => buttonIn(document.querySelector('[role="dialog"]'), 'Generar código').click());
  expect(learningApi.code).toHaveBeenCalledWith('one');
  expect(dialogText()).toContain('Retomar actividad');
  expect(dialogText()).toContain('0038');
  expect(dialogText()).toContain('Continúa en la tarea 13 de 32');
});

test('una actividad en pausa se retoma con un código sin pasos intermedios', async () => {
  learningApi.code.mockResolvedValue({ code: '7410', expires_at: '2026-12-21T10:00:00Z' });
  await open();
  const leo = host.querySelectorAll('tbody tr')[1];
  expect(leo.textContent).toContain('Leo');
  expect(leo.textContent).toContain('En pausa');
  await act(async () => buttonIn(leo, 'Retomar').click());
  expect(learningApi.code).toHaveBeenCalledWith('two');
  expect(dialogText()).toContain('Leo · Prueba de cribado');
  expect(dialogText()).toContain('7410');
});
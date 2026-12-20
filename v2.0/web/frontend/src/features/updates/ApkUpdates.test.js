import React from 'react';
import { createRoot } from 'react-dom/client';
import { act as legacyAct } from 'react-dom/test-utils';
import { ThemeProvider } from '@mui/material';
import ApkUpdates from './ApkUpdates';
import { apkApi } from './apkApi';
import theme from '../../theme';

jest.mock('./apkApi', () => ({
  apkApi: { list: jest.fn(), begin: jest.fn(), transfer: jest.fn(), verify: jest.fn(), publish: jest.fn() },
}));

const act = React.act || legacyAct;
let host;
let root;
let dashboard;

beforeEach(() => {
  global.IS_REACT_ACT_ENVIRONMENT = true;
  jest.clearAllMocks();
  host = document.createElement('div');
  document.body.appendChild(host);
  root = createRoot(host);
  dashboard = { configured: true, releases: [], current_version_code: null, max_bytes: 157286400 };
  apkApi.list.mockImplementation(async () => dashboard);
});

afterEach(async () => {
  await act(async () => root.unmount());
  host.remove();
});

const button = (text, container = host) =>
  [...container.querySelectorAll('button')].find(node => node.textContent === text);
const click = async node => {
  expect(node).toBeTruthy();
  await act(async () => node.click());
};

test('sube y verifica antes de pedir confirmación para publicar', async () => {
  const draft = { id: 'draft-1', version_code: 12, version_name: '1.1.2', status: 'draft' };
  apkApi.begin.mockResolvedValue({ id: draft.id, upload_url: 'https://blob.example.test/apk?write=1' });
  apkApi.transfer.mockImplementation(async (_url, _file, progress) => progress(100));
  apkApi.verify.mockImplementation(async () => {
    dashboard = { ...dashboard, releases: [draft] };
    return draft;
  });
  apkApi.publish.mockImplementation(async () => {
    const published = { ...draft, status: 'published' };
    dashboard = { ...dashboard, releases: [published], current_version_code: 12 };
    return published;
  });
  await act(async () => root.render(<ThemeProvider theme={theme}><ApkUpdates /></ThemeProvider>));
  expect(button('Publicar')).toBeUndefined();
  const input = host.querySelector('input[type=file]');
  const file = new File(['simulado'], 'DyslexiaApp.apk');
  Object.defineProperty(input, 'files', { value: [file] });
  await act(async () => input.dispatchEvent(new Event('change', { bubbles: true })));
  await click(button('Subir y verificar'));
  expect(apkApi.begin).toHaveBeenCalledWith(file, '');
  expect(apkApi.verify).toHaveBeenCalledWith(draft.id);
  expect(apkApi.publish).not.toHaveBeenCalled();
  await click(button('Publicar'));
  await click(button('Confirmar publicación', document.querySelector('[role=dialog]')));
  expect(apkApi.publish).toHaveBeenCalledWith(draft.id);
  expect(host.textContent).toContain('Versión 1.1.2 publicada.');
});

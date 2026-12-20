import axios from 'axios';
import api from '../../services/api';

const adminPath = '/api/admin/apk-updates';

export const apkApi = {
  list: async () => (await api.get(adminPath)).data.data,
  begin: async (file, notes) => (await api.post(`${adminPath}/uploads`, {
    byte_size: file.size, notes,
  })).data.data,
  async transfer(url, file, progress) {
    if (new URL(url).protocol !== 'https:') throw new Error('La carga requiere HTTPS.');
    // No usar el cliente administrativo: el permiso de la carga va en el enlace de Azure.
    await axios.put(url, file, {
      headers: { 'x-ms-blob-type': 'BlockBlob', 'Content-Type': 'application/vnd.android.package-archive' },
      timeout: 20 * 60 * 1000,
      onUploadProgress: ({ loaded }) => progress(Math.min(100, Math.round(loaded * 100 / file.size))),
    });
  },
  verify: async id => (await api.post(`${adminPath}/${id}/verify`, {}, { timeout: 130000 })).data.data,
  publish: async id => (await api.post(`${adminPath}/${id}/publish`)).data.data,
};

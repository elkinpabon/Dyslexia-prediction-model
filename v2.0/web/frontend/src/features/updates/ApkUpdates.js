import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  Alert, Box, Button, Chip, Dialog, DialogActions, DialogContent, DialogTitle,
  LinearProgress, Paper, Stack, Table, TableBody, TableCell, TableContainer,
  TableHead, TableRow, TextField, Typography,
} from '@mui/material';
import { EmptyState, formatDate, LoadingState, PageHeader } from '../../components/PanelUI';
import { apkApi } from './apkApi';

function errorText(error, fallback) {
  return error.response?.data?.message || fallback;
}

export default function ApkUpdates() {
  const [data, setData] = useState(null);
  const [file, setFile] = useState(null);
  const [notes, setNotes] = useState('');
  const [phase, setPhase] = useState('');
  const [percent, setPercent] = useState(0);
  const [ticket, setTicket] = useState(null);
  const [candidate, setCandidate] = useState(null);
  const [error, setError] = useState('');
  const [message, setMessage] = useState('');
  const fileInput = useRef(null);
  const busy = useRef(false);

  const load = useCallback(async () => {
    try {
      setData(await apkApi.list());
    } catch (err) {
      setError(errorText(err, 'No se pudieron consultar las actualizaciones.'));
    }
  }, []);
  useEffect(() => { load(); }, [load]);

  const selectFile = event => {
    setFile(event.target.files[0] || null);
    setTicket(null);
    setError('');
    setMessage('');
  };

  const upload = async event => {
    event.preventDefault();
    if (busy.current) return;
    if (!file || !/\.apk$/i.test(file.name) || file.size <= 0 || file.size > data.max_bytes) {
      setError(`Selecciona un archivo .apk de hasta ${data.max_bytes / 1048576} MiB.`);
      return;
    }
    busy.current = true;
    setError('');
    setMessage('');
    try {
      let uploaded = ticket;
      if (!uploaded) {
        setPhase('Subiendo el APK');
        setPercent(0);
        uploaded = await apkApi.begin(file, notes);
        await apkApi.transfer(uploaded.upload_url, file, setPercent);
        setTicket(uploaded);
      }
      setPhase('Verificando paquete, firma y versión');
      const draft = await apkApi.verify(uploaded.id);
      setMessage(`Versión ${draft.version_name} (${draft.version_code}) verificada. Ya puedes publicarla.`);
      setTicket(null);
      setFile(null);
      setNotes('');
      if (fileInput.current) fileInput.current.value = '';
      await load();
    } catch (err) {
      setError(errorText(err, 'No se completó la carga o la verificación. Comprueba la conexión e inténtalo de nuevo.'));
      if ([409, 422].includes(err.response?.status)) setTicket(null);
    } finally {
      busy.current = false;
      setPhase('');
    }
  };

  const publish = async () => {
    if (busy.current || !candidate) return;
    busy.current = true;
    setPhase('Publicando la actualización');
    setError('');
    setMessage('');
    try {
      const release = await apkApi.publish(candidate.id);
      setCandidate(null);
      setMessage(`Versión ${release.version_name} publicada. Aparecerá al abrir DyslexiaApp.`);
      await load();
    } catch (err) {
      setCandidate(null);
      setError(errorText(err, 'No se pudo publicar la actualización.'));
    } finally {
      busy.current = false;
      setPhase('');
    }
  };

  return <>
    <PageHeader title="Actualizaciones Android"
      description="Verifica el instalador y elige cuándo publicarlo."
      onRefresh={load} loading={Boolean(phase)} />
    {error && <Alert severity="error" sx={{ mb: 2 }}>{error}</Alert>}
    {message && <Alert severity="success" sx={{ mb: 2 }}>{message}</Alert>}
    {!data ? (!error && <LoadingState />) : <>
      {!data.configured && <Alert severity="warning" sx={{ mb: 2 }}>
        Falta configurar Azure Blob Storage o el certificado de distribución. Aún no se pueden subir APK.
      </Alert>}
      <Paper component="form" onSubmit={upload} sx={{ p: { xs: 2, sm: 3 }, mb: 3 }}>
        <Stack spacing={2} alignItems="flex-start">
          <Stack direction="row" alignItems="center" spacing={1.5}>
            <img src="/logo.png" width="42" height="42" alt="" />
            <Box>
              <Typography variant="h6">Nueva versión</Typography>
              <Typography variant="body2" color="text.secondary">
                APK universal firmado · Máximo {data.max_bytes / 1048576} MiB
                {data.current_version_code != null && ` · Compilación superior a ${data.current_version_code}`}
              </Typography>
            </Box>
          </Stack>
          <Box sx={{ width: '100%', p: 2, bgcolor: 'background.default', border: '1px dashed #acafc9', borderRadius: 1 }}>
            <Typography component="label" htmlFor="apk-file" variant="subtitle2">Archivo APK</Typography>
            <Box component="input" type="file" id="apk-file" ref={fileInput}
              accept=".apk,application/vnd.android.package-archive" onChange={selectFile}
              disabled={!data.configured || Boolean(phase)} sx={{ display: 'block', mt: 1, maxWidth: '100%',
                '&::file-selector-button': { border: '1px solid #cccde1', borderRadius: 6, p: 1.25,
                  bgcolor: 'white', color: 'primary.dark', fontWeight: 650, mr: 1, cursor: 'pointer' } }} />
          </Box>
          <TextField label="Novedades de la versión" fullWidth multiline minRows={2}
            value={notes} disabled={!data.configured || Boolean(phase) || Boolean(ticket)} inputProps={{ maxLength: 1500 }}
            onChange={event => setNotes(event.target.value)} />
          {phase && <Box role="status" sx={{ width: '100%' }}>
            <Typography variant="body2">{phase}</Typography>
            <LinearProgress sx={{ mt: 0.5 }} variant={phase === 'Subiendo el APK' ? 'determinate' : 'indeterminate'} value={percent} />
          </Box>}
          <Button type="submit" variant="contained" disabled={!data.configured || !file || Boolean(phase)}>
            {ticket ? 'Reintentar verificación' : 'Subir y verificar'}
          </Button>
        </Stack>
      </Paper>
      <Typography variant="h6" sx={{ mb: 2 }}>Historial de versiones</Typography>
      {data.releases.length === 0 ? <EmptyState title="Todavía no hay versiones verificadas" /> :
        <TableContainer component={Paper}>
          <Table aria-label="Versiones de Android" sx={{ minWidth: 520 }}>
            <TableHead><TableRow>
              <TableCell>Versión</TableCell><TableCell>Compilación</TableCell><TableCell>Estado</TableCell>
              <TableCell>Publicada</TableCell><TableCell>Acción</TableCell>
            </TableRow></TableHead>
            <TableBody>{data.releases.map(release => {
              const active = release.version_code === data.current_version_code;
              const canPublish = release.status === 'draft' && release.version_code > (data.current_version_code ?? 0);
              return <TableRow key={release.id}>
                <TableCell component="th" scope="row">{release.version_name}</TableCell>
                <TableCell>{release.version_code}</TableCell>
                <TableCell><Chip size="small" color={active ? 'success' : 'default'}
                  label={active ? 'Disponible' : release.status === 'draft' ? 'Borrador' : 'Publicación anterior'} /></TableCell>
                <TableCell>{formatDate(release.published_at)}</TableCell>
                <TableCell>{canPublish && <Button size="small" disabled={Boolean(phase)}
                  onClick={() => setCandidate(release)}>Publicar</Button>}</TableCell>
              </TableRow>;
            })}</TableBody>
          </Table>
        </TableContainer>}
    </>}
    {candidate && <Dialog open onClose={() => { if (!phase) setCandidate(null); }}>
      <DialogTitle>Publicar versión {candidate.version_name}</DialogTitle>
      <DialogContent>
        <Typography>La compilación {candidate.version_code} se ofrecerá a las instalaciones compatibles que tengan una versión anterior.</Typography>
        {candidate.notes && <Typography sx={{ mt: 2, whiteSpace: 'pre-wrap' }}>{candidate.notes}</Typography>}
      </DialogContent>
      <DialogActions>
        <Button disabled={Boolean(phase)} onClick={() => setCandidate(null)}>Cancelar</Button>
        <Button disabled={Boolean(phase)} variant="contained" onClick={publish}>Confirmar publicación</Button>
      </DialogActions>
    </Dialog>}
  </>;
}

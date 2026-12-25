import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  Alert, Box, Button, Checkbox, Chip, Dialog, DialogActions, DialogContent, DialogTitle,
  FormControlLabel, LinearProgress, MenuItem, Paper, Stack, Table, TableBody, TableCell,
  TableContainer, TableHead, TableRow, TextField, Typography,
} from '@mui/material';
import { useNavigate } from 'react-router-dom';
import { EmptyState, formatDate, LoadingState, PageHeader } from '../../components/PanelUI';
import { apiService } from '../../services/api';
import { adultAuth, learningApi } from './learningApi';

const statuses = {
  assigned: ['Por iniciar', 'default'],
  in_progress: ['En curso', 'info'],
  stale: ['Sin actualización', 'warning'],
  pending_result: ['Pendiente de resultado', 'warning'],
  completed: ['Finalizada', 'success'],
};

function Status({ assignment }) {
  const [label, color] = statuses[assignment?.status] || ['Sin actividad', 'default'];
  return <Chip size="small" label={label} color={color} variant="outlined" />;
}

export default function LearningDashboard({ admin = false }) {
  const navigate = useNavigate();
  const [data, setData] = useState(null);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [room, setRoom] = useState('all');
  const [status, setStatus] = useState('all');
  const [dialog, setDialog] = useState(null);
  const loading = useRef(false);
  const acting = useRef(false);
  const active = useRef(false);

  const handleError = useCallback(err => {
    if (!admin && err.response?.status === 401) {
      adultAuth.clear();
      navigate('/acceso-adultos', { replace: true });
      return;
    }
    setError(err.response?.data?.message || 'No se pudo completar la solicitud. Inténtalo de nuevo.');
  }, [admin, navigate]);

  const load = useCallback(async () => {
    if (loading.current) return;
    loading.current = true;
    try {
      const dashboard = await (admin ? apiService.getLearningDashboard() : learningApi.dashboard());
      if (active.current) setData(dashboard);
    } catch (err) {
      if (active.current) handleError(err);
    } finally {
      loading.current = false;
    }
  }, [admin, handleError]);

  useEffect(() => {
    active.current = true;
    load();
    const timer = setInterval(() => { if (!document.hidden) load(); }, 15000);
    return () => {
      active.current = false;
      clearInterval(timer);
    };
  }, [load]);

  const change = async operation => {
    if (acting.current) return;
    acting.current = true;
    setBusy(true);
    setError('');
    try {
      await operation();
      await load();
    } catch (err) {
      handleError(err);
    } finally {
      acting.current = false;
      setBusy(false);
    }
  };
  const close = () => { if (!busy) setDialog(null); };
  const apply = event => {
    event.preventDefault();
    change(async () => {
      if (dialog.kind === 'classroom') await learningApi.classroom(dialog.name.trim());
      if (dialog.kind === 'profile') {
        await learningApi.profile({
          client_id: dialog.clientId, name: dialog.name.trim(), age: Number(dialog.age),
          gender: dialog.gender, consent: dialog.consent, native_lang: dialog.nativeLang, other_lang: dialog.otherLang,
          classroom_id: room === 'all' || room === 'family' ? null : room,
        });
      }
      if (dialog.kind === 'assign') await learningApi.assign(dialog.student.id, dialog.activity, dialog.clientId);
      if (dialog.kind === 'enroll') await learningApi.enroll(dialog.student.id, dialog.classroom || null);
      if (dialog.kind === 'cancel') await learningApi.cancel(dialog.student.assignment.id);
      setDialog(null);
    });
  };
  const showCode = student => change(async () => {
    const code = await learningApi.code(student.assignment.id);
    setDialog({ kind: 'code', ...code });
  });
  const showHistory = student => change(async () => {
    const rows = await learningApi.history(student.id);
    setDialog({ kind: 'history', student, rows });
  });
  const visible = data?.students.filter(student => {
    const sameRoom = room === 'all' || (room === 'family' ? !student.classroom_id : room === student.classroom_id);
    return sameRoom && (status === 'all' || status === student.assignment?.status);
  }) || [];
  const isForm = dialog && ['classroom', 'profile', 'assign', 'enroll', 'cancel'].includes(dialog.kind);
  const titles = {
    classroom: 'Nueva aula', profile: 'Nuevo perfil', assign: 'Asignar actividad', enroll: 'Cambiar aula',
    cancel: 'Cancelar actividad', code: 'Código de estudiante', history: 'Historial de actividades',
  };

  return <>
    <PageHeader eyebrow={admin ? 'Administración' : 'DyslexiaApp'} title="Seguimiento de estudiantes"
      description="Consulta el último avance recibido, las actividades pendientes y las pruebas entregadas."
      onRefresh={() => { setError(''); load(); }} loading={busy} />
    {error && <Alert severity="error" sx={{ mb: 2 }}>{error}</Alert>}
    {!data ? (!error && <LoadingState />) : <>
      <Stack direction={{ xs: 'column', sm: 'row' }} spacing={2} sx={{ mb: 2 }} flexWrap="wrap">
        <TextField select size="small" label="Aula" value={room} onChange={event => setRoom(event.target.value)} sx={{ minWidth: 168 }}>
          <MenuItem value="all">Todos los perfiles</MenuItem>
          <MenuItem value="family">Sin aula</MenuItem>
          {data.classrooms.map(item => <MenuItem key={item.id} value={item.id}>{item.name}</MenuItem>)}
        </TextField>
        <TextField select size="small" label="Estado" value={status} onChange={event => setStatus(event.target.value)} sx={{ minWidth: 168 }}>
          <MenuItem value="all">Todos los estados</MenuItem>
          {Object.entries(statuses).map(([key, [label]]) => <MenuItem key={key} value={key}>{label}</MenuItem>)}
        </TextField>
        {!admin && <>
          <Button disabled={busy} variant="contained" onClick={() => setDialog({
            kind: 'profile', name: '', age: '', gender: '', consent: false, nativeLang: true, otherLang: false,
            clientId: crypto.randomUUID(),
          })}>Nuevo perfil</Button>
          {data.is_teacher
            ? <Button disabled={busy} variant="outlined" onClick={() => setDialog({ kind: 'classroom', name: '' })}>Nueva aula</Button>
            : <Button disabled={busy} variant="outlined" onClick={() => change(learningApi.enableTeacher)}>Activar modo docente</Button>}
        </>}
      </Stack>
      {visible.length === 0 ? <EmptyState title="No hay estudiantes con este filtro" /> :
        <TableContainer component={Paper}>
          <Table aria-label="Seguimiento de estudiantes" sx={{ minWidth: 610 }}>
            <TableHead><TableRow>
              <TableCell>Estudiante</TableCell><TableCell>Actividad</TableCell><TableCell>Estado</TableCell>
              <TableCell>Último avance</TableCell>{!admin && <TableCell>Acciones</TableCell>}
            </TableRow></TableHead>
            <TableBody>{visible.map(student => {
              const assignment = student.assignment;
              const open = ['assigned', 'in_progress', 'stale'].includes(assignment?.status);
              return <TableRow key={student.id}>
                <TableCell component="th" scope="row">{student.name}</TableCell>
                <TableCell>{assignment?.activity_name || '—'}</TableCell>
                <TableCell><Status assignment={assignment} /></TableCell>
                <TableCell>{assignment ? <Stack spacing={0.75}>
                  <Typography variant="body2">{assignment.completed_rounds} de {assignment.expected_rounds} rondas</Typography>
                  <LinearProgress variant="determinate" aria-label="Rondas recibidas" value={100 * assignment.completed_rounds / assignment.expected_rounds} />
                  <Typography variant="caption" color="text.secondary">{formatDate(assignment.updated_at)}</Typography>
                </Stack> : '—'}</TableCell>
                {!admin && <TableCell><Stack direction="row" flexWrap="wrap">
                  {open ? <>
                    <Button size="small" disabled={busy} onClick={() => showCode(student)}>Generar código</Button>
                    <Button size="small" disabled={busy} onClick={() => setDialog({ kind: 'cancel', student })}>Cancelar</Button>
                  </> : <Button size="small" disabled={busy} onClick={() => setDialog({
                    kind: 'assign', student, activity: data.activities[0]?.id, clientId: crypto.randomUUID(),
                  })}>Asignar</Button>}
                  {assignment?.status === 'pending_result' && <Button size="small" disabled={busy}
                    onClick={() => change(() => learningApi.evaluate(assignment.id))}>Consultar resultado</Button>}
                  <Button size="small" disabled={busy} onClick={() => showHistory(student)}>Historial</Button>
                  {data.classrooms.length > 0 && <Button size="small" disabled={busy} onClick={() =>
                    setDialog({ kind: 'enroll', student, classroom: student.classroom_id || '' })}>Cambiar aula</Button>}
                </Stack></TableCell>}
              </TableRow>;
            })}</TableBody>
          </Table>
        </TableContainer>}
    </>}
    {dialog && <Dialog open onClose={close} fullWidth maxWidth="sm">
      <Box component="form" onSubmit={apply}>
        <DialogTitle>{titles[dialog.kind]}</DialogTitle>
        <DialogContent>
          <Stack spacing={2} sx={{ pt: 1 }}>
            {busy && <LinearProgress />}
            {error && isForm && <Alert severity="error">{error}</Alert>}
            {['classroom', 'profile'].includes(dialog.kind) && <TextField autoFocus required label="Nombre" value={dialog.name}
              inputProps={{ maxLength: 100 }} onChange={event => setDialog({ ...dialog, name: event.target.value })} />}
            {dialog.kind === 'profile' && <>
              <TextField required label="Edad" type="number" value={dialog.age} helperText="De 7 a 12 años"
                inputProps={{ min: 7, max: 12, step: 1 }}
                onChange={event => setDialog({ ...dialog, age: event.target.value })} />
              <TextField required select label="Perfil" value={dialog.gender} onChange={event => setDialog({ ...dialog, gender: event.target.value })}>
                <MenuItem value="Male">Niño</MenuItem><MenuItem value="Female">Niña</MenuItem>
              </TextField>
              <FormControlLabel label="El español es su lengua materna" control={<Checkbox checked={dialog.nativeLang}
                onChange={event => setDialog({ ...dialog, nativeLang: event.target.checked })} />} />
              <FormControlLabel label="Habla otro idioma además del español" control={<Checkbox checked={dialog.otherLang}
                onChange={event => setDialog({ ...dialog, otherLang: event.target.checked })} />} />
              <FormControlLabel label="Confirmo que tengo autorización para registrar estos datos" control={<Checkbox required checked={dialog.consent}
                onChange={event => setDialog({ ...dialog, consent: event.target.checked })} />} />
            </>}
            {dialog.kind === 'assign' && <TextField select label="Actividad" value={dialog.activity}
              onChange={event => setDialog({ ...dialog, activity: event.target.value })}>
              {data.activities.map(activity => <MenuItem key={activity.id} value={activity.id}>{activity.name}</MenuItem>)}
            </TextField>}
            {dialog.kind === 'enroll' && <TextField select label="Aula de destino" value={dialog.classroom}
              onChange={event => setDialog({ ...dialog, classroom: event.target.value })}>
              <MenuItem value="">Sin aula</MenuItem>
              {data.classrooms.map(item => <MenuItem key={item.id} value={item.id}>{item.name}</MenuItem>)}
            </TextField>}
            {dialog.kind === 'cancel' && <Typography>Se perderá el avance no entregado de esta actividad y el código dejará de funcionar.</Typography>}
            {dialog.kind === 'code' && <>
              <Typography variant="h2" textAlign="center">{dialog.code}</Typography>
              <Typography>En el otro dispositivo: abre la app, toca «Soy estudiante» e ingresa este código.</Typography>
              <Typography variant="body2" color="text.secondary">Un solo uso · Vence: {formatDate(dialog.expires_at)}</Typography>
            </>}
            {dialog.kind === 'history' && <>
              <Typography variant="subtitle1">{dialog.student.name}</Typography>
              {dialog.rows.length === 0 ? <Typography>Todavía no hay actividades entregadas.</Typography> :
                dialog.rows.map(row => <Box key={row.id} sx={{ borderBottom: 1, borderColor: 'divider', pb: 1 }}>
                  <Typography>{row.activity_name} · {formatDate(row.updated_at)}</Typography>
                  <Status assignment={row} />
                  {row.result && <Typography variant="body2">Riesgo orientativo: {row.result.risk_level}. {row.result.recommendation}</Typography>}
                </Box>)}
            </>}
          </Stack>
        </DialogContent>
        <DialogActions>
          <Button disabled={busy} onClick={close}>Cerrar</Button>
          {isForm && <Button disabled={busy} type="submit" variant="contained">{dialog.kind === 'cancel' ? 'Confirmar cancelación' : 'Guardar'}</Button>}
        </DialogActions>
      </Box>
    </Dialog>}
  </>;
}

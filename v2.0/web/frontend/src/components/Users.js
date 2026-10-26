import React, { useEffect, useState } from 'react';
import { Avatar, Box, Paper, Table, TableBody, TableCell, TableContainer, TableHead, TableRow, Typography, Chip, IconButton, Dialog, DialogTitle, DialogContent, DialogActions, Button, Grid, Stack, TextField, InputAdornment, MenuItem, TablePagination, Tooltip, Alert } from '@mui/material';
import VisibilityRounded from '@mui/icons-material/VisibilityRounded';
import SearchRounded from '@mui/icons-material/SearchRounded';
import PeopleAltRounded from '@mui/icons-material/PeopleAltRounded';
import FaceRounded from '@mui/icons-material/FaceRounded';
import { apiService } from '../services/api';
import { EmptyState, LoadError, LoadingState, PageHeader, RiskChip, formatDate, formatPercent } from './PanelUI';

export default function Users() {
  const [rows, setRows] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [search, setSearch] = useState('');
  const [profile, setProfile] = useState('all');
  const [page, setPage] = useState(0);
  const [pageSize, setPageSize] = useState(10);
  const [selected, setSelected] = useState(null);
  const [evaluations, setEvaluations] = useState([]);
  const [detailsLoading, setDetailsLoading] = useState(false);
  const [detailsError, setDetailsError] = useState('');

  const loadData = async () => {
    setLoading(true); setError('');
    try {
      const [usersResponse, childrenResponse] = await Promise.all([apiService.getUsers(), apiService.getChildren()]);
      const children = childrenResponse.data || [];
      setRows((usersResponse.data || []).flatMap(user => {
        const profiles = children.filter(child => child.user_id === user.id);
        return profiles.length ? profiles.map(child => ({ tutorId: user.id, tutorName: user.name, childId: child.id, childName: child.name, childAge: child.age })) : [{ tutorId: user.id, tutorName: user.name, childId: null }];
      }));
      setPage(0);
    } catch (_) { setError('No se pudieron cargar los usuarios y perfiles. Inténtalo de nuevo.'); }
    finally { setLoading(false); }
  };
  useEffect(() => { loadData(); }, []);

  const viewDetails = async row => {
    setSelected(row); setEvaluations([]); setDetailsError(''); setDetailsLoading(true);
    try {
      const response = row.childId ? await apiService.getAllResults() : await apiService.getResultsByUser(row.tutorId);
      setEvaluations(row.childId ? (response.data || []).filter(r => r.child_id === row.childId) : response.data || []);
    } catch (_) { setDetailsError('No se pudo consultar el historial de evaluaciones.'); }
    finally { setDetailsLoading(false); }
  };
  const filtered = rows.filter(row => {
    const query = search.trim().toLocaleLowerCase('es');
    return [row.tutorName, row.childName, row.tutorId, row.childId].some(value => String(value || '').toLocaleLowerCase('es').includes(query)) && (profile === 'all' || (profile === 'with' ? Boolean(row.childId) : !row.childId));
  });
  const tutorCount = new Set(rows.map(row => row.tutorId)).size;

  return <Box>
    <PageHeader title="Usuarios y perfiles" description="Consulta los tutores, sus niños y el historial de evaluaciones." onRefresh={loadData} loading={loading} />
    <LoadError error={error} onRetry={loadData} />
    <Grid container spacing={2} sx={{ mb: 3 }}>{[
      { label: 'Tutores en esta consulta', count: tutorCount, icon: <PeopleAltRounded /> },
      { label: 'Perfiles de niños cargados', count: rows.filter(row => row.childId).length, icon: <FaceRounded /> },
    ].map(item => <Grid item xs={12} sm={6} key={item.label}><Paper sx={{ p: 2.5 }}><Stack direction="row" alignItems="center" spacing={2}><Avatar variant="rounded" sx={{ bgcolor: 'primary.light', color: 'primary.main' }}>{item.icon}</Avatar><Box><Typography variant="h5">{loading ? '—' : item.count}</Typography><Typography variant="body2" color="text.secondary">{item.label}</Typography></Box></Stack></Paper></Grid>)}</Grid>
    <Paper sx={{ overflow: 'hidden' }}>
      <Stack spacing={2} direction={{ xs: 'column', sm: 'row' }} sx={{ p: 2.5 }}>
        <TextField fullWidth label="Buscar tutor, niño o ID" value={search} onChange={event => { setSearch(event.target.value); setPage(0); }} InputProps={{ startAdornment: <InputAdornment position="start"><SearchRounded fontSize="small" /></InputAdornment> }} />
        <TextField select label="Perfiles" value={profile} onChange={event => { setProfile(event.target.value); setPage(0); }} sx={{ minWidth: 200 }}><MenuItem value="all">Todos los tutores</MenuItem><MenuItem value="with">Con perfil de niño</MenuItem><MenuItem value="without">Sin perfil de niño</MenuItem></TextField>
        {(search || profile !== 'all') && <Button onClick={() => { setSearch(''); setProfile('all'); setPage(0); }}>Limpiar</Button>}
      </Stack>
      {loading ? <Box sx={{ p: 3 }}><LoadingState /></Box> : <>
        <TableContainer><Table sx={{ minWidth: 650 }} aria-label="Tutores y perfiles de niños"><TableHead><TableRow><TableCell>Tutor</TableCell><TableCell>Perfil del niño</TableCell><TableCell>Edad</TableCell><TableCell>Identificador</TableCell><TableCell align="right">Historial</TableCell></TableRow></TableHead>
          <TableBody>{filtered.slice(page * pageSize, (page + 1) * pageSize).map(row => <TableRow hover key={`${row.tutorId}-${row.childId}`}>
            <TableCell><Stack direction="row" spacing={1.5} alignItems="center"><Avatar sx={{ width: 34, height: 34, bgcolor: '#edf0fa', color: 'secondary.main', fontSize: 13 }}>{(row.tutorName || 'T').slice(0, 2).toUpperCase()}</Avatar><Typography variant="body2" fontWeight={600}>{row.tutorName || '—'}</Typography></Stack></TableCell>
            <TableCell>{row.childName || <Chip size="small" label="Sin perfil" variant="outlined" />}</TableCell><TableCell>{row.childAge != null ? `${row.childAge} años` : '—'}</TableCell><TableCell sx={{ color: 'text.secondary', overflowWrap: 'anywhere', maxWidth: 220 }}>{row.childId || row.tutorId}</TableCell>
            <TableCell align="right"><Tooltip title="Ver historial"><IconButton aria-label={`Ver historial de ${row.childName || row.tutorName}`} color="primary" onClick={() => viewDetails(row)}><VisibilityRounded fontSize="small" /></IconButton></Tooltip></TableCell>
          </TableRow>)}</TableBody></Table></TableContainer>
        {!filtered.length && <EmptyState title={rows.length ? 'No encontramos coincidencias' : 'Aún no hay usuarios'} description={rows.length ? 'Prueba otro nombre o limpia los filtros.' : 'Los tutores aparecerán cuando sus datos se registren en el servidor.'} />}
        <TablePagination component="div" count={filtered.length} page={page} rowsPerPage={pageSize} onPageChange={(_, next) => setPage(next)} onRowsPerPageChange={event => { setPageSize(Number(event.target.value)); setPage(0); }} rowsPerPageOptions={[10, 25, 50]} labelRowsPerPage="Filas:" labelDisplayedRows={({ from, to, count }) => `${from}–${to} de ${count}`} getItemAriaLabel={type => type === 'next' ? 'Página siguiente' : 'Página anterior'} />
      </>}
    </Paper>
    <Typography variant="caption" color="text.secondary" sx={{ display: 'block', mt: 1.5 }}>Los listados corresponden a los registros recibidos en esta consulta del servidor.</Typography>
    <Dialog open={Boolean(selected)} onClose={() => setSelected(null)} maxWidth="md" fullWidth>
      <DialogTitle>Historial de {selected?.childName || selected?.tutorName}</DialogTitle>
      <DialogContent><Grid container spacing={2} sx={{ my: 1, mb: 3 }}>{[
        ['Tutor', selected?.tutorName], ['ID del tutor', selected?.tutorId], ...(selected?.childId ? [['Niño', selected.childName], ['Edad', `${selected.childAge} años`], ['ID del niño', selected.childId]] : []),
      ].map(([label, value]) => <Grid item xs={12} sm={6} key={label}><Typography variant="caption" color="text.secondary">{label}</Typography><Typography variant="body2" sx={{ overflowWrap: 'anywhere' }}>{value || '—'}</Typography></Grid>)}</Grid>
        <Typography variant="h6" sx={{ mb: 2 }}>Evaluaciones ({evaluations.length})</Typography>
        {detailsLoading ? <LoadingState /> : detailsError ? <Alert severity="error" action={<Button color="inherit" onClick={() => viewDetails(selected)}>Reintentar</Button>}>{detailsError}</Alert> : evaluations.length ? <TableContainer><Table sx={{ minWidth: 520 }} size="small"><TableHead><TableRow><TableCell>Actividad</TableCell><TableCell>Fecha</TableCell><TableCell>Resultado</TableCell><TableCell>Probabilidad</TableCell><TableCell>Riesgo</TableCell></TableRow></TableHead><TableBody>{evaluations.map((r, i) => <TableRow key={r.id ?? i}><TableCell>{r.activity_name || '—'}</TableCell><TableCell>{formatDate(r.timestamp)}</TableCell><TableCell>{r.result === 'SÍ' ? 'Con alerta' : r.result === 'NO' ? 'Sin alerta' : r.result || '—'}</TableCell><TableCell>{formatPercent(r.probability)}</TableCell><TableCell><RiskChip level={r.risk_level} /></TableCell></TableRow>)}</TableBody></Table></TableContainer> : <EmptyState title="Sin evaluaciones registradas" />}
      </DialogContent><DialogActions><Button variant="outlined" onClick={() => setSelected(null)}>Cerrar</Button></DialogActions>
    </Dialog>
  </Box>;
}

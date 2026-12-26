import React, { useState, useEffect } from 'react';
import { Box, Paper, Table, TableBody, TableCell, TableContainer, TableHead, TableRow, Typography, Chip, TextField, MenuItem, Grid, IconButton, Dialog, DialogTitle, DialogContent, DialogActions, Button, Stack, InputAdornment, TablePagination, TableSortLabel, Tooltip, LinearProgress, Accordion, AccordionSummary, AccordionDetails } from '@mui/material';
import VisibilityRounded from '@mui/icons-material/VisibilityRounded';
import SearchRounded from '@mui/icons-material/SearchRounded';
import ExpandMoreRounded from '@mui/icons-material/ExpandMoreRounded';
import FilterAltOutlined from '@mui/icons-material/FilterAltOutlined';
import { apiService } from '../services/api';
import { EmptyState, LoadError, LoadingState, PageHeader, RiskChip, resultLabel, resultColor, formatPercent, formatDate, formatDuration } from './PanelUI';

export default function Results() {
  const [results, setResults] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [search, setSearch] = useState('');
  const [filterResult, setFilterResult] = useState('all');
  const [filterRisk, setFilterRisk] = useState('all');
  const [selected, setSelected] = useState(null);
  const [page, setPage] = useState(0);
  const [pageSize, setPageSize] = useState(10);
  const [sort, setSort] = useState({ field: 'timestamp', direction: 'desc' });

  const loadData = async () => {
    setLoading(true); setError('');
    try { const response = await apiService.getAllResults(); setResults(response.data || []); setPage(0); }
    catch (_) { setError('No se pudieron cargar las evaluaciones. Comprueba la conexión y vuelve a intentarlo.'); }
    finally { setLoading(false); }
  };
  useEffect(() => { loadData(); }, []);

  const filtered = results.filter(r => {
    const query = search.trim().toLocaleLowerCase('es');
    return [r.userName, r.user_id, r.activity_name, r.child_id].some(value => String(value || '').toLocaleLowerCase('es').includes(query)) && (filterResult === 'all' || resultLabel(r) === filterResult) && (filterRisk === 'all' || r.risk_level === filterRisk);
  }).sort((a, b) => {
    const left = sort.field === 'timestamp' ? new Date(a.timestamp).getTime() || 0 : Number(a.probability) || 0;
    const right = sort.field === 'timestamp' ? new Date(b.timestamp).getTime() || 0 : Number(b.probability) || 0;
    return (left - right) * (sort.direction === 'asc' ? 1 : -1);
  });
  const changeSort = field => { setSort({ field, direction: sort.field === field && sort.direction === 'desc' ? 'asc' : 'desc' }); setPage(0); };
  const reset = () => { setSearch(''); setFilterRisk('all'); setFilterResult('all'); setPage(0); };

  return <Box>
    <PageHeader title="Resultados de cribado" description="Cada resultado es orientativo. El nivel medio puede incluir pruebas con y sin alerta." onRefresh={loadData} loading={loading} />
    <LoadError error={error} onRetry={loadData} />
    <Paper sx={{ p: 2.5, mb: 3 }}>
      <Stack direction="row" spacing={1} alignItems="center" sx={{ mb: 2 }}><FilterAltOutlined fontSize="small" color="primary" /><Typography variant="subtitle2" fontWeight={700}>Filtrar evaluaciones</Typography></Stack>
      <Grid container spacing={2}>
        <Grid item xs={12} md={5}><TextField fullWidth label="Buscar usuario, actividad o ID" value={search} onChange={e => { setSearch(e.target.value); setPage(0); }} InputProps={{ startAdornment: <InputAdornment position="start"><SearchRounded fontSize="small" /></InputAdornment> }} /></Grid>
        <Grid item xs={12} sm={6} md={3}><TextField select fullWidth label="Resultado" value={filterResult} onChange={e => { setFilterResult(e.target.value); setPage(0); }}><MenuItem value="all">Todos los resultados</MenuItem><MenuItem value="Con alerta">Con alerta (SÍ)</MenuItem><MenuItem value="Sin alerta">Sin alerta (NO)</MenuItem><MenuItem value="No concluyente">No concluyente</MenuItem></TextField></Grid>
        <Grid item xs={12} sm={6} md={3}><TextField select fullWidth label="Nivel de riesgo" value={filterRisk} onChange={e => { setFilterRisk(e.target.value); setPage(0); }}><MenuItem value="all">Todos los niveles</MenuItem>{['Bajo', 'Medio', 'Alto', 'No concluyente'].map(level => <MenuItem key={level} value={level}>{level}</MenuItem>)}</TextField></Grid>
        <Grid item xs={12} md={1}><Button sx={{ px: 0, minWidth: 0 }} onClick={reset} disabled={!search && filterResult === 'all' && filterRisk === 'all'}>Limpiar</Button></Grid>
      </Grid>
    </Paper>
    <Paper sx={{ overflow: 'hidden' }}>
      <Stack direction="row" alignItems="center" flexWrap="wrap" gap={1.5} sx={{ p: 2.5 }}>
        <Typography variant="h6">Evaluaciones</Typography>
        <Chip label={filtered.length} size="small" variant="outlined" />
        <Typography variant="caption" color="text.secondary" sx={{ ml: { sm: 'auto' } }}>Registros cargados: {results.length}</Typography>
      </Stack>
      {loading ? <Box sx={{ p: 3 }}><LoadingState /></Box> : <>
        <TableContainer><Table sx={{ minWidth: 1000 }} aria-label="Resultados de evaluaciones"><TableHead><TableRow>
          <TableCell>Usuario</TableCell><TableCell>Actividad</TableCell><TableCell sortDirection={sort.field === 'timestamp' ? sort.direction : false}><TableSortLabel active={sort.field === 'timestamp'} direction={sort.field === 'timestamp' ? sort.direction : 'desc'} onClick={() => changeSort('timestamp')}>Fecha</TableSortLabel></TableCell><TableCell>Resultado</TableCell><TableCell sortDirection={sort.field === 'probability' ? sort.direction : false}><TableSortLabel active={sort.field === 'probability'} direction={sort.field === 'probability' ? sort.direction : 'desc'} onClick={() => changeSort('probability')}>Probabilidad</TableSortLabel></TableCell><TableCell>Riesgo</TableCell><TableCell>Duración</TableCell><TableCell align="right">Detalle</TableCell>
        </TableRow></TableHead><TableBody>{filtered.slice(page * pageSize, (page + 1) * pageSize).map((r, i) => <TableRow key={r.id ?? i} hover>
          <TableCell sx={{ maxWidth: 220, overflowWrap: 'anywhere', fontWeight: 600 }}>{r.userName || r.user_id || '—'}</TableCell><TableCell>{r.activity_name || '—'}</TableCell><TableCell sx={{ whiteSpace: 'nowrap' }}>{formatDate(r.timestamp)}</TableCell><TableCell><Chip size="small" label={resultLabel(r)} variant="outlined" color={resultColor(r)} /></TableCell><TableCell><Typography variant="body2" fontWeight={700}>{formatPercent(r.probability)}</Typography><LinearProgress aria-label={`Probabilidad: ${formatPercent(r.probability)}`} variant="determinate" value={Math.min(100, Math.max(0, Number(r.probability) || 0))} sx={{ height: 4, borderRadius: 2, mt: 0.75, bgcolor: 'primary.light', minWidth: 80 }} /></TableCell><TableCell><RiskChip level={r.risk_level} /></TableCell><TableCell sx={{ whiteSpace: 'nowrap' }}>{formatDuration(r.duration_seconds)}</TableCell><TableCell align="right"><Tooltip title="Ver evaluación"><IconButton color="primary" aria-label={`Ver evaluación de ${r.userName || r.user_id}`} onClick={() => setSelected(r)}><VisibilityRounded fontSize="small" /></IconButton></Tooltip></TableCell>
        </TableRow>)}</TableBody></Table></TableContainer>
        {!filtered.length && <EmptyState title={results.length ? 'No hay resultados con estos filtros' : 'Aún no hay evaluaciones'} description={results.length ? 'Ajusta la búsqueda o limpia los filtros para ver más registros.' : 'Las evaluaciones de la app aparecerán aquí cuando se reciban en el servidor.'} />}
        <TablePagination component="div" count={filtered.length} page={page} rowsPerPage={pageSize} onPageChange={(_, next) => setPage(next)} onRowsPerPageChange={e => { setPageSize(Number(e.target.value)); setPage(0); }} rowsPerPageOptions={[10, 25, 50]} labelRowsPerPage="Filas:" labelDisplayedRows={({ from, to, count }) => `${from}–${to} de ${count}`} getItemAriaLabel={type => type === 'next' ? 'Página siguiente' : 'Página anterior'} />
      </>}
    </Paper>
    <Dialog open={Boolean(selected)} onClose={() => setSelected(null)} maxWidth="md" fullWidth><DialogTitle>Detalle de la evaluación</DialogTitle><DialogContent>{selected && <>
      <Stack direction="row" alignItems="center" spacing={1.5} sx={{ bgcolor: 'background.default', borderRadius: 2, p: 2.5, my: 1, mb: 3 }}><Box sx={{ flex: 1 }}><Typography variant="caption" color="text.secondary">Probabilidad estimada</Typography><Typography variant="h4">{formatPercent(selected.probability)}</Typography></Box><RiskChip level={selected.risk_level} /></Stack>
      <Grid container spacing={3}>{[
        ['Usuario', selected.userName || selected.user_id], ['Actividad', selected.activity_name], ['Fecha', formatDate(selected.timestamp)], ['Resultado', resultLabel(selected)], ['Nivel de riesgo', selected.risk_level || '—'], ['Confianza', formatPercent(selected.confidence)], ['Duración', formatDuration(selected.duration_seconds)],
      ].map(([label, value]) => <Grid item xs={12} sm={6} key={label}><Typography variant="caption" color="text.secondary">{label}</Typography><Typography variant="body2" fontWeight={600} sx={{ overflowWrap: 'anywhere' }}>{value || '—'}</Typography></Grid>)}</Grid>
      {selected.details && <Accordion disableGutters sx={{ mt: 3, '&:before': { display: 'none' } }}><AccordionSummary expandIcon={<ExpandMoreRounded />}><Typography variant="subtitle2">Detalles adicionales de la evaluación</Typography></AccordionSummary><AccordionDetails><Box component="pre" sx={{ m: 0, p: 2, bgcolor: 'background.default', borderRadius: 2, whiteSpace: 'pre-wrap', overflowWrap: 'anywhere' }}>{JSON.stringify(selected.details, null, 2)}</Box></AccordionDetails></Accordion>}
    </>}</DialogContent><DialogActions><Button variant="outlined" onClick={() => setSelected(null)}>Cerrar</Button></DialogActions></Dialog>
  </Box>;
}

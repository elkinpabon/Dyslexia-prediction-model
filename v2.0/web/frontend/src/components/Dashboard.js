import React, { useState, useEffect } from 'react';
import { Box, Paper, Typography, Stack, Button, Table, TableHead, TableBody, TableRow, TableCell, TableContainer } from '@mui/material';
import ArrowForwardRounded from '@mui/icons-material/ArrowForwardRounded';
import { Link } from 'react-router-dom';
import { apiService } from '../services/api';
import { EmptyState, LoadError, LoadingState, PageHeader, RiskChip, formatDate, formatPercent } from './PanelUI';

const levels = [
  ['Bajo', '#318d77'], ['Medio', '#e6a43e'], ['Alto', '#e56951'], ['No concluyente', '#878ca6'],
];

export default function Dashboard() {
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [stats, setStats] = useState({});
  const [results, setResults] = useState([]);
  const [updatedAt, setUpdatedAt] = useState(null);

  const loadData = async () => {
    setLoading(true); setError('');
    try {
      const [summary, evaluations] = await Promise.all([apiService.getStatistics(), apiService.getAllResults()]);
      setStats(summary.data || {}); setResults(evaluations.data || []); setUpdatedAt(new Date());
    } catch (_) { setError('No se pudo cargar el resumen. Comprueba la conexión y vuelve a intentarlo.'); }
    finally { setLoading(false); }
  };
  useEffect(() => { loadData(); }, []);

  const metrics = [
    ['Tutores registrados', stats.total_users],
    ['Evaluaciones', stats.total_tests],
    ['Con alerta', stats.positive_tests],
    ['Riesgo promedio', stats.total_tests ? formatPercent(stats.average_risk) : '—'],
  ];
  const recent = [...results].sort((a, b) => new Date(b.timestamp) - new Date(a.timestamp)).slice(0, 5);
  const alerts = stats.positive_tests || 0;
  const negatives = stats.negative_tests || 0;
  const share = stats.total_tests ? 100 * alerts / stats.total_tests : 0;

  return <Box>
    <PageHeader title="Resumen general" description={updatedAt
      ? `Última actualización: ${formatDate(updatedAt)}` : 'Evaluaciones y perfiles registrados'}
      onRefresh={loadData} loading={loading} />
    <LoadError error={error} onRetry={loadData} />
    {loading ? <LoadingState /> : updatedAt && <>
      <Paper sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr 1fr', lg: 'repeat(4, 1fr)' },
        gap: '1px', bgcolor: 'divider', overflow: 'hidden', mb: 3 }}>
        {metrics.map(([title, value], i) => <Box key={title} sx={{ p: { xs: 2, sm: 3 }, bgcolor: i === 1 ? 'primary.main' : 'white',
          color: i === 1 ? 'white' : 'text.primary' }}>
          <Typography variant="body2" fontWeight={550}>{title}</Typography>
          <Typography sx={{ fontSize: { xs: 28, sm: 36 }, fontWeight: 680, letterSpacing: '-.04em', mt: .5 }}>{value ?? 0}</Typography>
        </Box>)}
      </Paper>
      <Box sx={{ display: 'grid', gridTemplateColumns: { xs: '1fr', lg: '2fr 3fr' }, gap: 3 }}>
        <Paper sx={{ p: 3 }}>
          <Typography variant="h6">Distribución de alertas</Typography>
          {stats.total_tests > 0 ? <Stack direction="row" flexWrap="wrap" gap={3} alignItems="center" sx={{ mt: 3 }}>
            <Box sx={{ width: 148, height: 148, borderRadius: '50%', display: 'grid', placeItems: 'center',
              background: `conic-gradient(#ec7258 ${share}%, #5451ce 0)` }}>
              <Stack alignItems="center" justifyContent="center" sx={{ bgcolor: 'white', borderRadius: '50%', width: 112, height: 112 }}>
                <Typography fontSize={24} fontWeight={700}>{formatPercent(share)}</Typography>
                <Typography variant="caption" color="text.secondary">con alerta</Typography>
              </Stack>
            </Box>
            <Stack spacing={2}>
              {[[alerts, 'Con alerta', '#ec7258'], [negatives, 'Sin alerta¹', '#5451ce']].map(([n, label, color]) =>
                <Box key={label}><Typography variant="body2"><Box component="span" sx={{ color, mr: 1 }}>●</Box>{label}</Typography>
                  <Typography fontSize={21} fontWeight={650}>{n}</Typography></Box>)}
            </Stack>
          </Stack> : <EmptyState title="Aún no hay evaluaciones" />}
          {!!stats.total_tests && <Typography component="p" variant="caption" color="text.secondary" mt={2}>¹ Incluye los resultados no concluyentes.</Typography>}
        </Paper>
        <Paper sx={{ p: 3 }}>
          <Typography variant="h6">Niveles de riesgo</Typography>
          <Typography variant="body2" color="text.secondary">{results.length} {results.length === 1 ? 'evaluación' : 'evaluaciones'} en esta consulta</Typography>
          {results.length ? levels.map(([level, color]) => {
            const count = results.filter(row => row.risk_level === level).length;
            return <Box key={level} sx={{ display: 'grid', gridTemplateColumns: 'minmax(86px, 114px) 1fr auto',
              alignItems: 'center', gap: 1.5, mt: 2.25 }}>
              <Typography variant="body2">{level}</Typography>
              <Box sx={{ height: 10, bgcolor: '#eff0f7', borderRadius: 1 }}>
                <Box sx={{ width: `${100 * count / results.length}%`, bgcolor: color, height: '100%', borderRadius: 1 }} />
              </Box>
              <Typography variant="body2" fontWeight={700} textAlign="right" minWidth={24}>{count}</Typography>
            </Box>;
          }) : <EmptyState title="Sin datos de riesgo" />}
        </Paper>
      </Box>
      <Paper sx={{ mt: 3, overflow: 'hidden' }}>
        <Stack direction="row" flexWrap="wrap" alignItems="center" justifyContent="space-between" sx={{ px: 3, py: 2 }}>
          <Typography variant="h6">Evaluaciones recientes</Typography>
          <Button component={Link} to="/results" endIcon={<ArrowForwardRounded />}>Ver resultados</Button>
        </Stack>
        {recent.length ? <TableContainer><Table sx={{ minWidth: 530 }}>
          <TableHead><TableRow><TableCell>Usuario</TableCell><TableCell>Fecha</TableCell>
            <TableCell>Probabilidad</TableCell><TableCell>Nivel de riesgo</TableCell></TableRow></TableHead>
          <TableBody>{recent.map((r, i) => <TableRow key={r.id ?? i} hover>
            <TableCell>{r.userName || r.user_id || '—'}</TableCell><TableCell>{formatDate(r.timestamp)}</TableCell>
            <TableCell>{formatPercent(r.probability)}</TableCell><TableCell><RiskChip level={r.risk_level} /></TableCell>
          </TableRow>)}</TableBody>
        </Table></TableContainer> : <EmptyState />}
      </Paper>
      <Typography component="p" color="text.secondary" variant="caption" mt={2}>
        El cribado orienta la consulta con un especialista. No confirma ni descarta la dislexia.
      </Typography>
    </>}
  </Box>;
}

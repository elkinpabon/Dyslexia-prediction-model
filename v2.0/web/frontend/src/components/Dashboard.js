import React, { useState, useEffect } from 'react';
import { Box, Card, CardContent, Grid, Typography, Paper, Stack, Button, Table, TableHead, TableBody, TableRow, TableCell, TableContainer } from '@mui/material';
import PeopleAltRounded from '@mui/icons-material/PeopleAltRounded';
import AssessmentRounded from '@mui/icons-material/AssessmentRounded';
import TrendingUpRounded from '@mui/icons-material/TrendingUpRounded';
import FlagRounded from '@mui/icons-material/FlagRounded';
import ArrowForwardRounded from '@mui/icons-material/ArrowForwardRounded';
import { Link } from 'react-router-dom';
import { PieChart, Pie, Cell, ResponsiveContainer, Legend, Tooltip, BarChart, Bar, XAxis, YAxis, CartesianGrid } from 'recharts';
import { apiService } from '../services/api';
import { EmptyState, LoadError, LoadingState, PageHeader, RiskChip, formatDate, formatPercent } from './PanelUI';

const COLORS = ['#21876e', '#bd5364', '#c28b32'];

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
    { title: 'Tutores registrados', value: stats.total_users || 0, note: 'Cuentas en el sistema', icon: <PeopleAltRounded />, color: 'primary.main', bg: 'primary.light' },
    { title: 'Evaluaciones realizadas', value: stats.total_tests || 0, note: 'Cribados recibidos', icon: <AssessmentRounded />, color: 'secondary.main', bg: '#edf0fa' },
    { title: 'Alertas generadas', value: stats.positive_tests || 0, note: 'Resultados con alerta', icon: <FlagRounded />, color: 'error.main', bg: '#fbeef0' },
    { title: 'Riesgo promedio', value: formatPercent(stats.average_risk || 0), note: 'Promedio de probabilidades', icon: <TrendingUpRounded />, color: 'warning.main', bg: '#fcf4e5' },
  ];
  const pieData = [{ name: 'Sin alerta', value: stats.negative_tests || 0 }, { name: 'Con alerta', value: stats.positive_tests || 0 }];
  const riskData = ['Bajo', 'Medio', 'Alto', 'No concluyente'].map(name => ({ name, value: results.filter(r => r.risk_level === name).length }));
  const recent = [...results].sort((a, b) => new Date(b.timestamp) - new Date(a.timestamp)).slice(0, 5);

  return <Box>
    <PageHeader eyebrow="Tu espacio de seguimiento" title="Resumen general" description="Una mirada a los perfiles y a las evaluaciones del sistema." onRefresh={loadData} loading={loading} />
    <LoadError error={error} onRetry={loadData} />
    {loading ? <LoadingState /> : <>
      <Grid container spacing={2.5} sx={{ mb: 3 }}>
        {metrics.map(metric => <Grid item xs={12} sm={6} lg={3} key={metric.title}><Card sx={{ height: '100%' }}><CardContent sx={{ p: 3 }}>
          <Stack direction="row" justifyContent="space-between" spacing={1}><Typography variant="body2" color="text.secondary" fontWeight={600}>{metric.title}</Typography><Box sx={{ p: 1, borderRadius: 2, color: metric.color, bgcolor: metric.bg, display: 'flex' }}>{metric.icon}</Box></Stack>
          <Typography sx={{ fontSize: 36, fontWeight: 750, letterSpacing: '-0.04em', fontVariantNumeric: 'tabular-nums', mt: 1 }}>{metric.value}</Typography><Typography variant="caption" color="text.secondary">{metric.note}</Typography>
        </CardContent></Card></Grid>)}
      </Grid>
      <Grid container spacing={3}>
        <Grid item xs={12} lg={6}><Paper sx={{ p: { xs: 2, sm: 3 }, height: '100%' }}><Typography variant="h6">Distribución de alertas</Typography><Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>Resultado global de todas las evaluaciones</Typography>
          {stats.total_tests > 0 ? <Box role="img" aria-label={`Sin alerta: ${stats.negative_tests || 0}. Con alerta: ${stats.positive_tests || 0}.`}><ResponsiveContainer width="100%" height={290}><PieChart><Pie data={pieData} innerRadius={70} outerRadius={100} paddingAngle={4} dataKey="value" stroke="none" isAnimationActive={false}>{pieData.map((entry, i) => <Cell key={entry.name} fill={COLORS[i]} />)}</Pie><Tooltip /><Legend iconType="circle" /></PieChart></ResponsiveContainer></Box> : <EmptyState title="Aún no hay evaluaciones" description="La distribución se mostrará al recibir el primer cribado." />}
        </Paper></Grid>
        <Grid item xs={12} lg={6}><Paper sx={{ p: { xs: 2, sm: 3 }, height: '100%' }}><Typography variant="h6">Niveles de riesgo</Typography><Typography variant="body2" color="text.secondary" sx={{ mb: 2 }}>Distribución de los registros cargados ({results.length})</Typography>
          {results.length ? <Box role="img" aria-label={riskData.map(r => `${r.name}: ${r.value}`).join('. ')}><ResponsiveContainer width="100%" height={290}><BarChart data={riskData} margin={{ top: 20, right: 10, left: -25, bottom: 0 }}><CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#e2e9ef" /><XAxis dataKey="name" axisLine={false} tickLine={false} /><YAxis allowDecimals={false} axisLine={false} tickLine={false} /><Tooltip cursor={{ fill: '#f4f7fa' }} /><Bar dataKey="value" name="Evaluaciones" radius={[7, 7, 0, 0]} maxBarSize={60} isAnimationActive={false}>{riskData.map((r, i) => <Cell key={r.name} fill={[COLORS[0], COLORS[2], COLORS[1]][i]} />)}</Bar></BarChart></ResponsiveContainer></Box> : <EmptyState title="Sin datos de riesgo" />}
        </Paper></Grid>
      </Grid>
      <Paper sx={{ mt: 3, overflow: 'hidden' }}><Stack direction={{ xs: 'column', sm: 'row' }} spacing={1} alignItems={{ sm: 'center' }} justifyContent="space-between" sx={{ p: 3 }}><Box><Typography variant="h6">Evaluaciones recientes</Typography><Typography variant="body2" color="text.secondary">Últimos registros dentro de la consulta cargada</Typography></Box><Button component={Link} to="/results" endIcon={<ArrowForwardRounded />}>Ver resultados</Button></Stack>
        {recent.length ? <TableContainer><Table sx={{ minWidth: 530 }}><TableHead><TableRow><TableCell>Usuario</TableCell><TableCell>Fecha</TableCell><TableCell>Probabilidad</TableCell><TableCell>Nivel de riesgo</TableCell></TableRow></TableHead><TableBody>{recent.map((r, i) => <TableRow key={r.id ?? i} hover><TableCell>{r.userName || r.user_id || '—'}</TableCell><TableCell>{formatDate(r.timestamp)}</TableCell><TableCell>{formatPercent(r.probability)}</TableCell><TableCell><RiskChip level={r.risk_level} /></TableCell></TableRow>)}</TableBody></Table></TableContainer> : <EmptyState />}
      </Paper>
      {updatedAt && <Typography variant="caption" color="text.secondary" sx={{ display: 'block', mt: 2 }}>Última actualización: {updatedAt.toLocaleTimeString('es-ES')}</Typography>}
    </>}
  </Box>;
}

import React from 'react';
import { Alert, Box, Button, Chip, Skeleton, Stack, Typography } from '@mui/material';
import RefreshRounded from '@mui/icons-material/RefreshRounded';
import SearchOffRounded from '@mui/icons-material/SearchOffRounded';

export function PageHeader({ eyebrow, title, description, onRefresh, loading }) {
  return <Stack direction={{ xs: 'column', sm: 'row' }} justifyContent="space-between" alignItems={{ xs: 'stretch', sm: 'center' }} spacing={2} sx={{ mb: 3.5 }}>
    <Box><Typography variant="overline" color="primary.main">{eyebrow || 'Administración'}</Typography><Typography variant="h4" component="h1" sx={{ mt: 0.5, mb: 1, fontSize: { xs: '1.55rem', sm: '1.85rem' } }}>{title}</Typography><Typography variant="body2" color="text.secondary">{description}</Typography></Box>
    {onRefresh && <Button variant="outlined" startIcon={<RefreshRounded />} onClick={onRefresh} disabled={loading} sx={{ flexShrink: 0, bgcolor: 'background.paper' }}>Actualizar</Button>}
  </Stack>;
}

export function LoadError({ error, onRetry }) {
  return error ? <Alert severity="error" sx={{ mb: 3 }} action={<Button color="inherit" onClick={onRetry}>Reintentar</Button>}>{error}</Alert> : null;
}

export function LoadingState() {
  return <Box role="status" aria-label="Cargando información" sx={{ py: 2 }}><Skeleton variant="rounded" height={100} sx={{ mb: 2 }} />{[0, 1, 2, 3].map(i => <Skeleton key={i} height={58} />)}</Box>;
}

export function EmptyState({ title = 'Sin registros todavía', description = 'Los datos aparecerán aquí cuando estén disponibles.' }) {
  return <Stack alignItems="center" spacing={1.5} sx={{ py: 7, px: 3, textAlign: 'center' }}><SearchOffRounded sx={{ fontSize: 44, color: 'text.secondary' }} /><Typography variant="subtitle1">{title}</Typography><Typography variant="body2" color="text.secondary">{description}</Typography></Stack>;
}

export function RiskChip({ level }) {
  return <Chip size="small" variant="outlined" label={level || 'No disponible'} color={{ Bajo: 'success', Medio: 'warning', Alto: 'error' }[level] || 'default'} />;
}

// Un cribado no concluyente no debe leerse como «sin alerta».
export const resultLabel = row => row.risk_level === 'No concluyente' ? 'No concluyente' : row.result === 'SÍ' ? 'Con alerta' : row.result === 'NO' ? 'Sin alerta' : row.result || 'No disponible';
const RESULT_COLORS = { 'Con alerta': 'error', 'Sin alerta': 'success' };
export const resultColor = row => RESULT_COLORS[resultLabel(row)] || 'default';

export const formatPercent = value => Number.isFinite(Number(value)) && value != null ? `${Number(value).toFixed(1)}%` : '—';
export const formatDate = value => value && !Number.isNaN(new Date(value).getTime()) ? new Date(value).toLocaleString('es-ES', { day: '2-digit', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' }) : '—';
export const formatDuration = value => value != null && Number.isFinite(Number(value)) ? `${Math.floor(Number(value) / 60)} min ${Math.round(Number(value) % 60)} s` : '—';

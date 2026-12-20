import React, { useState } from 'react';
import { BrowserRouter, Routes, Route, Navigate, NavLink, useLocation, useNavigate } from 'react-router-dom';
import { Avatar, Box, Button, CssBaseline, Drawer, IconButton, List, ListItemButton, ListItemIcon, ListItemText, Stack, Toolbar, Typography, ThemeProvider } from '@mui/material';
import DashboardRounded from '@mui/icons-material/DashboardRounded';
import PeopleAltRounded from '@mui/icons-material/PeopleAltRounded';
import AssessmentRounded from '@mui/icons-material/AssessmentRounded';
import LogoutRounded from '@mui/icons-material/LogoutRounded';
import MenuRounded from '@mui/icons-material/MenuRounded';
import MenuBookRounded from '@mui/icons-material/MenuBookRounded';
import ChevronRightRounded from '@mui/icons-material/ChevronRightRounded';
import SystemUpdateRounded from '@mui/icons-material/SystemUpdateRounded';
import Dashboard from './components/Dashboard';
import Users from './components/Users';
import Results from './components/Results';
import Login from './components/Login';
import LearningDashboard from './features/learning/LearningDashboard';
import { adultAuth } from './features/learning/learningApi';
import ApkUpdates from './features/updates/ApkUpdates';
import { authService } from './services/api';
import theme from './theme';

const drawerWidth = 260;
const items = [
  { text: 'Resumen general', icon: <DashboardRounded />, path: '/dashboard', description: 'Indicadores y actividad' },
  { text: 'Usuarios y perfiles', icon: <PeopleAltRounded />, path: '/users', description: 'Tutores y niños' },
  { text: 'Resultados', icon: <AssessmentRounded />, path: '/results', description: 'Evaluaciones de cribado' },
  { text: 'Seguimiento', icon: <AssessmentRounded />, path: '/seguimiento', description: 'Actividades de estudiantes' },
  { text: 'Actualizaciones Android', icon: <SystemUpdateRounded />, path: '/actualizaciones', description: 'Publicación de APK' },
];

function RequireAuth({ children }) {
  return authService.isAuthenticated() ? children : <Navigate to="/login" replace />;
}

function AdultLayout() {
  const navigate = useNavigate();
  if (!adultAuth.isAuthenticated()) return <Navigate to="/acceso-adultos" replace />;
  const logout = async () => {
    try { await adultAuth.logout(); }
    catch (_) { /* La sesión local ya se eliminó. */ }
    finally { navigate('/acceso-adultos', { replace: true }); }
  };
  return <Box sx={{ maxWidth: 1450, mx: 'auto', p: { xs: 2, sm: 4 } }}>
    <Stack component="header" direction="row" alignItems="center" justifyContent="space-between" sx={{ mb: 3 }}>
      <Typography variant="h6">DyslexiaApp</Typography>
      <Button onClick={logout} startIcon={<LogoutRounded />}>Cerrar sesión</Button>
    </Stack>
    <Box component="main"><LearningDashboard /></Box>
  </Box>;
}

function AdminLayout({ children }) {
  const [open, setOpen] = useState(false);
  const location = useLocation();
  const navigate = useNavigate();
  const current = items.find(item => item.path === location.pathname);
  const logout = () => { authService.logout(); navigate('/login', { replace: true }); };
  const navigation = (
    <Box sx={{ display: 'flex', flexDirection: 'column', height: '100%', p: 2.5, color: '#eaf2f7', bgcolor: '#142c40' }}>
      <Stack direction="row" spacing={1.5} alignItems="center" sx={{ py: 2, px: 1, mb: 4 }}>
        <Avatar variant="rounded" sx={{ bgcolor: '#087f8c', width: 42, height: 42 }}><MenuBookRounded /></Avatar>
        <Box><Typography variant="h6">DyslexiaApp</Typography><Typography variant="caption" sx={{ color: '#a9bdcd' }}>Panel administrativo</Typography></Box>
      </Stack>
      <Typography variant="overline" sx={{ color: '#a9bdcd', px: 1.5, mb: 1 }}>Espacio de trabajo</Typography>
      <List component="nav" aria-label="Navegación principal" sx={{ p: 0 }}>
        {items.map(item => <ListItemButton key={item.path} component={NavLink} to={item.path} onClick={() => setOpen(false)} selected={location.pathname === item.path}
          sx={{ borderRadius: 2, mb: 1, px: 1.5, py: 1.2, color: '#c6d6e2', '&.Mui-selected, &.active': { bgcolor: '#25475a', color: '#fff', '&:hover': { bgcolor: '#2c5367' } }, '&:hover': { bgcolor: '#203e52' } }}>
          <ListItemIcon sx={{ color: 'inherit', minWidth: 38 }}>{item.icon}</ListItemIcon>
          <ListItemText primary={item.text} secondary={item.description} primaryTypographyProps={{ fontSize: 14, fontWeight: 650 }} secondaryTypographyProps={{ fontSize: 11, color: '#a9bdcd' }} />
        </ListItemButton>)}
      </List>
      <Box sx={{ mt: 'auto', pt: 4 }}>
        <Box sx={{ p: 2, border: '1px solid #355165', borderRadius: 2, mb: 2 }}>
          <Typography variant="subtitle2">Detección temprana</Typography>
          <Typography variant="caption" sx={{ color: '#b1c3d0', display: 'block', mt: 0.75 }}>Información para acompañar el aprendizaje de cada niño.</Typography>
        </Box>
        <Button fullWidth onClick={logout} startIcon={<LogoutRounded />} sx={{ color: '#d2dfe8', justifyContent: 'flex-start' }}>Cerrar sesión</Button>
      </Box>
    </Box>
  );
  return <Box sx={{ display: 'flex', minHeight: '100vh' }}>
    <Box component="a" href="#main-content" sx={{ position: 'fixed', top: -100, left: 12, zIndex: 1500, bgcolor: 'background.paper', p: 2, '&:focus': { top: 12 } }}>Ir al contenido</Box>
    <Drawer variant="permanent" sx={{ display: { xs: 'none', md: 'block' }, width: drawerWidth, flexShrink: 0, '& .MuiDrawer-paper': { width: drawerWidth, border: 0 } }}>{navigation}</Drawer>
    <Drawer variant="temporary" open={open} onClose={() => setOpen(false)} sx={{ display: { md: 'none' }, '& .MuiDrawer-paper': { width: drawerWidth, border: 0 } }}>{navigation}</Drawer>
    <Box sx={{ flex: 1, minWidth: 0 }}>
      <Toolbar component="header" sx={{ bgcolor: 'background.paper', borderBottom: 1, borderColor: 'divider', gap: 1, minHeight: '76px !important', px: { xs: 2, lg: 4 } }}>
        <IconButton aria-label="Abrir menú de navegación" onClick={() => setOpen(true)} sx={{ display: { md: 'none' } }}><MenuRounded /></IconButton>
        <Typography variant="body2" color="text.secondary" sx={{ display: { xs: 'none', sm: 'block' } }}>Administración</Typography><ChevronRightRounded sx={{ color: 'text.disabled', display: { xs: 'none', sm: 'block' } }} fontSize="small" />
        <Typography variant="body2" fontWeight={650}>{current?.text || 'Panel'}</Typography>
        <Stack direction="row" spacing={1.25} alignItems="center" sx={{ ml: 'auto' }}>
          <Avatar sx={{ width: 34, height: 34, bgcolor: 'primary.light', color: 'primary.dark', fontSize: 13, fontWeight: 700 }}>AD</Avatar>
          <Box sx={{ display: { xs: 'none', sm: 'block' } }}><Typography variant="body2" fontWeight={650}>Administrador</Typography><Typography variant="caption" color="text.secondary">Gestión del sistema</Typography></Box>
        </Stack>
      </Toolbar>
      <Box component="main" id="main-content" tabIndex={-1} sx={{ p: { xs: 2, sm: 3, lg: 4 }, maxWidth: 1640, mx: 'auto', outline: 'none' }}>{children}</Box>
      <Box component="footer" sx={{ px: { xs: 2, lg: 4 }, py: 3 }}><Typography variant="caption" color="text.secondary">DyslexiaApp · Sistema de alerta temprana · Resultados orientativos</Typography></Box>
    </Box>
  </Box>;
}

export default function App() {
  return <ThemeProvider theme={theme}><CssBaseline /><BrowserRouter><Routes>
    <Route path="/login" element={<Login />} />
    <Route path="/acceso-adultos" element={<Login adult />} />
    <Route path="/mi-seguimiento" element={<AdultLayout />} />
    <Route path="/*" element={<RequireAuth><AdminLayout><Routes>
      <Route path="/" element={<Navigate to="/dashboard" replace />} />
      <Route path="/dashboard" element={<Dashboard />} />
      <Route path="/users" element={<Users />} />
      <Route path="/results" element={<Results />} />
      <Route path="/seguimiento" element={<LearningDashboard admin />} />
      <Route path="/actualizaciones" element={<ApkUpdates />} />
      <Route path="*" element={<Navigate to="/dashboard" replace />} />
    </Routes></AdminLayout></RequireAuth>} />
  </Routes></BrowserRouter></ThemeProvider>;
}

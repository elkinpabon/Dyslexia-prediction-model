import React, { useState } from 'react';
import { BrowserRouter, Routes, Route, Navigate, NavLink, useNavigate } from 'react-router-dom';
import { Box, Button, CssBaseline, Drawer, IconButton, List, ListItemButton, ListItemIcon, ListItemText, Stack, Typography, ThemeProvider } from '@mui/material';
import DashboardOutlined from '@mui/icons-material/DashboardOutlined';
import PeopleAltOutlined from '@mui/icons-material/PeopleAltOutlined';
import AssessmentOutlined from '@mui/icons-material/AssessmentOutlined';
import LogoutRounded from '@mui/icons-material/LogoutRounded';
import MenuRounded from '@mui/icons-material/MenuRounded';
import Brand from './components/Brand';
import SchoolOutlined from '@mui/icons-material/SchoolOutlined';
import SystemUpdateOutlined from '@mui/icons-material/SystemUpdateOutlined';
import Dashboard from './components/Dashboard';
import Users from './components/Users';
import Results from './components/Results';
import Login from './components/Login';
import LearningDashboard from './features/learning/LearningDashboard';
import { adultAuth } from './features/learning/learningApi';
import ApkUpdates from './features/updates/ApkUpdates';
import { authService } from './services/api';
import theme from './theme';

const drawerWidth = 246;
const items = [
  { text: 'Resumen', icon: <DashboardOutlined />, path: '/dashboard' },
  { text: 'Usuarios y perfiles', icon: <PeopleAltOutlined />, path: '/users' },
  { text: 'Resultados', icon: <AssessmentOutlined />, path: '/results' },
  { text: 'Seguimiento', icon: <SchoolOutlined />, path: '/seguimiento' },
  { text: 'Versiones Android', icon: <SystemUpdateOutlined />, path: '/actualizaciones' },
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
    <Stack component="header" direction="row" flexWrap="wrap" alignItems="center" justifyContent="space-between" sx={{ mb: 3 }}>
      <Brand compact />
      <Button onClick={logout} startIcon={<LogoutRounded />}>Cerrar sesión</Button>
    </Stack>
    <Box component="main"><LearningDashboard /></Box>
  </Box>;
}

function AdminLayout({ children }) {
  const [open, setOpen] = useState(false);
  const navigate = useNavigate();
  const logout = () => { authService.logout(); navigate('/login', { replace: true }); };
  const navigation = (
    <Stack sx={{ minHeight: '100%', px: 2, py: 3, borderRight: 1, borderColor: 'divider' }}>
      <Box sx={{ pl: 1.25, mb: 5 }}><Brand compact /></Box>
      <List component="nav" aria-label="Navegación principal" disablePadding>
        {items.map((item, i) => <React.Fragment key={item.path}>
          {(i === 0 || i === 4) && <Typography component="div" variant="overline" color="text.secondary"
            sx={{ pl: 1.5, mt: i ? 4 : 0, mb: 1 }}>{i ? 'Aplicación' : 'Administración'}</Typography>}
          <ListItemButton component={NavLink} to={item.path} onClick={() => setOpen(false)}
            sx={{ px: 1.5, py: 1.1, mb: .5, borderRadius: '9px', color: 'text.secondary',
              '&.active': { color: 'primary.dark', bgcolor: 'primary.light' } }}>
            <ListItemIcon sx={{ color: 'inherit', minWidth: 36 }}>{item.icon}</ListItemIcon>
            <ListItemText primary={item.text} primaryTypographyProps={{ fontWeight: 620, fontSize: 15 }} />
          </ListItemButton>
        </React.Fragment>)}
      </List>
      <Box sx={{ mt: 'auto', pt: 4 }}>
        <Button fullWidth onClick={logout} startIcon={<LogoutRounded />}
          sx={{ color: 'text.secondary', justifyContent: 'flex-start' }}>Cerrar sesión</Button>
      </Box>
    </Stack>
  );
  return <Box sx={{ display: 'flex', minHeight: '100vh' }}>
    <Box component="a" href="#main-content" sx={{ position: 'fixed', top: -100, left: 12, zIndex: 1500, bgcolor: 'background.paper', p: 2, '&:focus': { top: 12 } }}>Ir al contenido</Box>
    <Drawer variant="permanent" sx={{ display: { xs: 'none', md: 'block' }, width: drawerWidth, flexShrink: 0, '& .MuiDrawer-paper': { width: drawerWidth, border: 0 } }}>{navigation}</Drawer>
    <Drawer variant="temporary" open={open} onClose={() => setOpen(false)} sx={{ display: { md: 'none' }, '& .MuiDrawer-paper': { width: drawerWidth, border: 0 } }}>{navigation}</Drawer>
    <Box sx={{ flex: 1, minWidth: 0 }}>
      <Stack component="header" direction="row" alignItems="center" spacing={1.5}
        sx={{ display: { md: 'none' }, p: 1.5, bgcolor: 'white', borderBottom: 1, borderColor: 'divider' }}>
        <IconButton aria-label="Abrir menú de navegación" onClick={() => setOpen(true)}><MenuRounded /></IconButton>
        <Brand compact />
      </Stack>
      <Box component="main" id="main-content" tabIndex={-1}
        sx={{ p: { xs: 2, sm: 3, lg: 5 }, maxWidth: 1450, mx: 'auto', outline: 'none' }}>{children}</Box>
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

import React, { useEffect, useRef, useState } from 'react';
import {
  Alert, Box, Button, CircularProgress, IconButton,
  InputAdornment, Stack, TextField, Typography,
} from '@mui/material';
import ArrowForwardRounded from '@mui/icons-material/ArrowForwardRounded';
import LockOutlined from '@mui/icons-material/LockOutlined';
import SchoolOutlined from '@mui/icons-material/SchoolOutlined';
import AdminPanelSettingsOutlined from '@mui/icons-material/AdminPanelSettingsOutlined';
import Brand from './Brand';
import { ReactComponent as Reading } from '../reading.svg';
import PersonOutlineRounded from '@mui/icons-material/PersonOutlineRounded';
import VisibilityOffRounded from '@mui/icons-material/VisibilityOffRounded';
import VisibilityRounded from '@mui/icons-material/VisibilityRounded';
import { Link, useNavigate } from 'react-router-dom';
import { authService } from '../services/api';
import { adultAuth } from '../features/learning/learningApi';

export default function Login({ adult = false }) {
  const navigate = useNavigate();
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [touched, setTouched] = useState({});
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);
  const [showPassword, setShowPassword] = useState(false);
  const [capsLock, setCapsLock] = useState(false);
  const errorRef = useRef(null);
  const usernameRef = useRef(null);
  const passwordRef = useRef(null);
  const submitting = useRef(false);

  useEffect(() => { if (error) errorRef.current?.focus(); }, [error]);

  const handleSubmit = async event => {
    event.preventDefault();
    if (submitting.current) return;
    setTouched({ username: true, password: true });
    setError('');
    if (!username.trim() || !password) {
      (!username.trim() ? usernameRef : passwordRef).current?.focus();
      return;
    }
    submitting.current = true;
    setLoading(true);
    try {
      await (adult ? adultAuth : authService).login(username.trim(), password);
      navigate(adult ? '/mi-seguimiento' : '/dashboard', { replace: true });
    } catch (err) {
      setError(err.response?.data?.message || 'No pudimos conectar con el servidor. Comprueba tu conexión e inténtalo de nuevo.');
    } finally {
      submitting.current = false;
      setLoading(false);
    }
  };

  const usernameError = touched.username && !username.trim();
  const passwordError = touched.password && !password;

  return (
    <Box component="main" sx={{ minHeight: '100dvh', display: 'grid', bgcolor: 'white',
      gridTemplateColumns: { md: '1fr 1fr' }, gridTemplateRows: { xs: 'auto 1fr', md: '1fr' } }}>
      <Box sx={{ bgcolor: '#e6e7ff', position: 'relative', m: { md: 2 }, borderRadius: { md: '24px' },
        display: 'flex', alignItems: 'center', justifyContent: { xs: 'space-between', md: 'center' },
        px: { xs: 3, md: 0 }, overflow: 'hidden' }}>
        <Box sx={{ position: { md: 'absolute' }, top: '5%', left: '7%' }}><Brand /></Box>
        <Box component={Reading} aria-hidden="true" sx={{ width: { xs: '30%', md: '92%' }, maxWidth: { xs: 150, md: 660 },
          maxHeight: { md: '68vh' }, my: { xs: 1.5, md: 8 }, transform: { md: 'translateY(4%)' } }} />
      </Box>
      <Box sx={{ display: 'grid', placeItems: 'center', px: { xs: 3, sm: 6 }, py: 5 }}>
        <Box sx={{ width: '100%', maxWidth: 398 }}>
          <Typography variant="overline" color="primary.main">{adult ? 'Docentes y familias' : 'Panel administrativo'}</Typography>
          <Typography component="h1" variant="h4" sx={{ fontSize: { xs: 30, sm: 44 }, mt: 1, mb: 1.5 }}>Iniciar sesión</Typography>
          <Typography color="text.secondary" sx={{ mb: 4 }}>{adult ? 'Usa tu cuenta de la app para consultar las actividades de tus estudiantes.' : 'Ingresa con tu cuenta de administrador.'}</Typography>

          {error && <Alert ref={errorRef} tabIndex={-1} severity="error" sx={{ mb: 3 }}>
            <Typography variant="body2" fontWeight={700}>No se pudo iniciar sesión</Typography>{error}
          </Alert>}

          <Box component="form" noValidate onSubmit={handleSubmit} aria-busy={loading}
            sx={{ '& label': { position: 'static', transform: 'none', mb: 1, fontWeight: 650, fontSize: 14, color: 'text.primary' },
              '& legend, & .MuiFormLabel-asterisk': { display: 'none' }, '& fieldset': { top: 0 }, '& input': { fontSize: 16 } }}>
            <Stack spacing={2.5}>
              <TextField id="login-username" name="username" inputRef={usernameRef} fullWidth size="medium"
                label="Usuario" placeholder="Ingresa tu usuario" value={username} required
                autoComplete="username" autoCapitalize="none" autoCorrect="off" disabled={loading}
                error={Boolean(usernameError)} helperText={usernameError ? 'Ingresa tu nombre de usuario.' : undefined}
                onChange={event => setUsername(event.target.value)} onBlur={() => setTouched(value => ({ ...value, username: true }))}
                inputProps={{ spellCheck: false }}
                InputProps={{ startAdornment: <InputAdornment position="start"><PersonOutlineRounded sx={{ fontSize: 21 }} /></InputAdornment> }}
              />
              <TextField id="login-password" name="password" inputRef={passwordRef} fullWidth size="medium"
                label="Contraseña" placeholder="Ingresa tu contraseña" value={password} required
                type={showPassword ? 'text' : 'password'} autoComplete="current-password" disabled={loading}
                error={Boolean(passwordError)} helperText={passwordError ? 'Ingresa tu contraseña.' : capsLock ? 'Bloq Mayús está activado.' : undefined}
                onChange={event => setPassword(event.target.value)}
                onKeyUp={event => setCapsLock(event.getModifierState('CapsLock'))}
                onKeyDown={event => setCapsLock(event.getModifierState('CapsLock'))}
                onBlur={() => { setTouched(value => ({ ...value, password: true })); setCapsLock(false); }}
                InputProps={{
                  startAdornment: <InputAdornment position="start"><LockOutlined sx={{ fontSize: 20 }} /></InputAdornment>,
                  endAdornment: <InputAdornment position="end"><IconButton edge="end" disabled={loading}
                    aria-label={showPassword ? 'Ocultar contraseña' : 'Mostrar contraseña'} aria-pressed={showPassword}
                    onMouseDown={event => event.preventDefault()} onClick={() => setShowPassword(value => !value)}>
                    {showPassword ? <VisibilityOffRounded sx={{ fontSize: 21 }} /> : <VisibilityRounded sx={{ fontSize: 21 }} />}
                  </IconButton></InputAdornment>,
                }}
              />
            </Stack>
            <Button type="submit" fullWidth variant="contained" disabled={loading} size="large"
              endIcon={!loading && <ArrowForwardRounded />} sx={{ mt: 3.5, minHeight: 52, borderRadius: '10px', fontSize: 15 }}>
              {loading ? <Stack direction="row" alignItems="center" spacing={1.25} role="status"><CircularProgress size={18} color="inherit" /><span>Iniciando sesión…</span></Stack> : 'Iniciar sesión'}
            </Button>
          </Box>
          <Button component={Link} to={adult ? '/login' : '/acceso-adultos'} fullWidth
            startIcon={adult ? <AdminPanelSettingsOutlined /> : <SchoolOutlined />}
            sx={{ mt: 4, borderTop: 1, borderColor: 'divider', pt: 3, borderRadius: 0 }}>
            {adult ? 'Acceso administrativo' : 'Acceso para docentes y familias'}
          </Button>
        </Box>
      </Box>
    </Box>
  );
}

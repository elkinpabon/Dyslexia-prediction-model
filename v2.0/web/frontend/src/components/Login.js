import React, { useEffect, useRef, useState } from 'react';
import {
  Alert, Box, Button, CircularProgress, IconButton,
  InputAdornment, Stack, TextField, Typography,
} from '@mui/material';
import ArrowForwardRounded from '@mui/icons-material/ArrowForwardRounded';
import LockOutlined from '@mui/icons-material/LockOutlined';
import MenuBookRounded from '@mui/icons-material/MenuBookRounded';
import PersonOutlineRounded from '@mui/icons-material/PersonOutlineRounded';
import VisibilityOffRounded from '@mui/icons-material/VisibilityOffRounded';
import VisibilityRounded from '@mui/icons-material/VisibilityRounded';
import { Link, useNavigate } from 'react-router-dom';
import { authService } from '../services/api';
import { adultAuth } from '../features/learning/learningApi';

function Brand({ adult }) {
  return (
    <Stack spacing={{ xs: 2, md: 4 }} alignItems={{ xs: 'center', md: 'flex-start' }} sx={{ textAlign: { xs: 'center', md: 'left' }, position: 'relative', zIndex: 1 }}>
      <Box sx={{ display: 'grid', placeItems: 'center', width: { xs: 64, md: 88 }, height: { xs: 64, md: 88 },
        borderRadius: { xs: '18px', md: '25px' }, bgcolor: 'primary.main', color: '#fff',
        backgroundImage: 'linear-gradient(145deg, rgba(255,255,255,0.12), rgba(0,0,0,0.08))',
        boxShadow: '0 10px 24px -12px rgba(8,127,140,0.45)' }}>
        <MenuBookRounded sx={{ fontSize: { xs: 36, md: 52 } }} />
      </Box>
      <Box>
        <Typography sx={{ fontSize: { xs: 25, md: 35 }, fontWeight: 750, letterSpacing: '-0.045em', lineHeight: 1.2 }}>DyslexiaApp</Typography>
        <Typography sx={{ color: 'primary.dark', fontSize: 14, fontWeight: 650, mt: 1.25 }}>{adult ? 'Docentes y familias' : 'Panel administrativo'}</Typography>
        <Box sx={{ width: 30, height: 2, bgcolor: 'primary.main', opacity: 0.5, my: 2.5, mx: { xs: 'auto', md: 0 }, display: { xs: 'none', md: 'block' } }} />
        <Typography variant="body2" color="text.secondary" sx={{ maxWidth: 245, mt: { xs: 1.5, md: 0 }, lineHeight: 1.8 }}>Consulta de perfiles y evaluaciones en un solo lugar.</Typography>
      </Box>
    </Stack>
  );
}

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
    <Box component="main" sx={{ minHeight: '100dvh', display: 'flex', flexDirection: 'column',
      bgcolor: 'background.default', px: { xs: 2.5, sm: 5 }, py: { xs: 3, sm: 4 },
      backgroundImage: 'radial-gradient(ellipse at 50% 42%, rgba(8,127,140,0.045), transparent 60%)' }}>
      <Box sx={{ flex: 1, display: 'flex', alignItems: 'center', justifyContent: 'center', py: { xs: 2, sm: 7 } }}>
        <Box sx={{ width: '100%', maxWidth: 920, display: 'flex', flexDirection: { xs: 'column', md: 'row' },
          minHeight: { md: 510 }, bgcolor: 'background.paper', border: 1, borderColor: 'divider', borderRadius: '24px', overflow: 'hidden',
          boxShadow: '0 24px 64px -32px rgba(23,43,64,0.22)' }}>
        <Box sx={{ flex: 1.1, minWidth: 0, p: { xs: 3, sm: 5, md: 6 }, display: 'flex', flexDirection: 'column', justifyContent: 'center' }}>
          <Typography component="h1" sx={{ fontSize: 30, lineHeight: 1.2, fontWeight: 700, letterSpacing: '-0.045em', mb: 1 }}>Bienvenido</Typography>
          <Typography variant="body2" color="text.secondary" sx={{ mb: 4 }}>Accede al panel de información.</Typography>

          {error && <Alert ref={errorRef} tabIndex={-1} severity="error" sx={{ mb: 3 }}>
            <Typography variant="body2" fontWeight={700}>No se pudo iniciar sesión</Typography>{error}
          </Alert>}

          <Box component="form" noValidate onSubmit={handleSubmit} aria-busy={loading}>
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
          <Button component={Link} to={adult ? '/login' : '/acceso-adultos'} sx={{ mt: 2, alignSelf: 'flex-start' }}>
            {adult ? 'Acceso administrativo' : 'Acceso para docentes y familias'}
          </Button>

        </Box>
        <Box component="aside" aria-label="DyslexiaApp" sx={{
          display: 'flex', alignItems: 'center', justifyContent: 'center', flex: 0.9,
          order: -1, px: { xs: 3, md: 6 }, py: { xs: 3.5, md: 6 }, position: 'relative', overflow: 'hidden',
          bgcolor: 'primary.light', borderRight: { md: 1 }, borderBottom: { xs: 1, md: 0 }, borderColor: 'divider',
        }}>
          <Box aria-hidden="true" sx={{ position: 'absolute', bottom: -140, right: -140, width: 300, height: 300,
            borderRadius: '50%', border: '1px solid rgba(8,127,140,0.08)',
            '&::after': { content: '""', position: 'absolute', inset: 35, borderRadius: '50%', border: '1px solid rgba(8,127,140,0.06)' } }} />
          <Brand adult={adult} />
        </Box>
        </Box>
      </Box>
      <Typography component="footer" variant="caption" color="text.secondary" textAlign="center">DyslexiaApp · Administración</Typography>
    </Box>
  );
}

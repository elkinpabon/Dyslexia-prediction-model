import '@fontsource-variable/lexend';
import { createTheme } from '@mui/material/styles';

const theme = createTheme({
  palette: {
    primary: { main: '#4946ca', dark: '#3935ac', light: '#edecff' },
    secondary: { main: '#3d468c' },
    background: { default: '#f7f8fc', paper: '#ffffff' },
    text: { primary: '#20223e', secondary: '#5e637b' },
    divider: '#e2e4ee',
    success: { main: '#187450' },
    warning: { main: '#986000' },
    error: { main: '#bd3649' },
  },
  shape: { borderRadius: 8 },
  typography: {
    fontFamily: '"Lexend Variable", Arial, sans-serif',
    h4: { fontSize: 34, fontWeight: 700, letterSpacing: '1px', lineHeight: 1.15 },
    h5: { fontSize: 22, fontWeight: 600, letterSpacing: '0.6px' },
    h6: { fontSize: 17, fontWeight: 600, letterSpacing: '0.3px' },
    subtitle1: { fontWeight: 600 },
    button: { textTransform: 'none', fontWeight: 600, letterSpacing: '0.4px' },
    body1: { fontSize: 17, letterSpacing: '0.4px', lineHeight: 1.55 },
    body2: { fontSize: 15, letterSpacing: '0.3px', lineHeight: 1.5 },
    caption: { fontSize: 13, letterSpacing: '0.3px', lineHeight: 1.45 },
    overline: { fontSize: '0.7rem', fontWeight: 700, letterSpacing: '0.09em' },
  },
  components: {
    MuiCssBaseline: { styleOverrides: {
      body: { margin: 0 },
      'button, input, select, textarea': { fontFamily: 'inherit' },
      '*': { boxSizing: 'border-box' },
      'button:focus-visible, a:focus-visible, [tabindex]:focus-visible': { outline: '3px solid #4946ca', outlineOffset: 3 },
      'a': { color: 'inherit' },
      'pre, input[type=file], input::file-selector-button': { fontFamily: 'inherit', fontSize: '0.85rem', overflowWrap: 'anywhere' },
      '@media (prefers-reduced-motion: reduce)': {
        '*, *::before, *::after': { animationDuration: '0.01ms !important', transitionDuration: '0.01ms !important', scrollBehavior: 'auto !important' },
      },
    } },
    MuiTablePagination: { styleOverrides: { toolbar: { flexWrap: 'wrap', padding: 6 }, actions: { marginLeft: 4 } } },
    MuiPaper: { defaultProps: { elevation: 0 }, styleOverrides: { rounded: { borderRadius: 15, border: '1px solid #e2e4ee' } } },
    MuiCard: { styleOverrides: { root: { boxShadow: '0 3px 14px rgba(23,43,64,0.035)' } } },
    MuiButton: { defaultProps: { disableElevation: true }, styleOverrides: { root: { borderRadius: 9, minHeight: 40, paddingInline: 16 } } },
    MuiTextField: { defaultProps: { size: 'small' } },
    MuiOutlinedInput: { styleOverrides: { root: { backgroundColor: '#fff', borderRadius: 9 } } },
    MuiTableCell: { styleOverrides: {
      head: { background: '#f5f6fb', color: '#5e637b', fontSize: '0.75rem', fontWeight: 700, whiteSpace: 'nowrap', borderBottom: '1px solid #e2e4ee' },
      body: { fontSize: '0.85rem', borderBottom: '1px solid #edf1f5', paddingBlock: 14, fontVariantNumeric: 'tabular-nums' },
    } },
    MuiTableRow: { styleOverrides: { root: { '&.MuiTableRow-hover:hover': { backgroundColor: '#f6f6ff' } } } },
    MuiChip: { styleOverrides: { root: { fontWeight: 650, borderRadius: 6 }, sizeSmall: { height: 27 } } },
    MuiDialog: { styleOverrides: { paper: { borderRadius: 18 }, paperScrollPaper: { maxHeight: 'calc(100% - 32px)' } } },
    MuiDialogTitle: { styleOverrides: { root: { padding: '24px 24px 16px', fontWeight: 700 } } },
    MuiDialogActions: { styleOverrides: { root: { padding: '16px 24px', borderTop: '1px solid #e2e4ee' } } },
    MuiAlert: { styleOverrides: { root: { borderRadius: 10 } } },
  },
});

export default theme;

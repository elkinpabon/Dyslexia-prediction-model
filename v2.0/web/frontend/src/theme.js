import { createTheme } from '@mui/material/styles';

const theme = createTheme({
  palette: {
    primary: { main: '#087f8c', dark: '#065762', light: '#e7f5f5' },
    secondary: { main: '#4660ac' },
    background: { default: '#f4f7fa', paper: '#ffffff' },
    text: { primary: '#172b40', secondary: '#586b7d' },
    divider: '#e2e9ef',
    success: { main: '#187450' },
    warning: { main: '#986000' },
    error: { main: '#bd3649' },
  },
  shape: { borderRadius: 12 },
  typography: {
    fontFamily: '"Segoe UI", Roboto, Helvetica, Arial, sans-serif',
    h4: { fontSize: '1.85rem', fontWeight: 750, letterSpacing: '-0.035em' },
    h5: { fontSize: '1.45rem', fontWeight: 700, letterSpacing: '-0.025em' },
    h6: { fontSize: '1.08rem', fontWeight: 700 },
    subtitle1: { fontWeight: 600 },
    button: { textTransform: 'none', fontWeight: 650 },
    body2: { lineHeight: 1.65 },
    overline: { fontSize: '0.7rem', fontWeight: 700, letterSpacing: '0.09em' },
  },
  components: {
    MuiCssBaseline: { styleOverrides: {
      body: { margin: 0 },
      '*': { boxSizing: 'border-box' },
      '*:focus-visible': { outline: '3px solid #087f8c', outlineOffset: 3 },
      'a': { color: 'inherit' },
      'pre': { fontSize: '0.8rem', overflowWrap: 'anywhere' },
      '@media (prefers-reduced-motion: reduce)': {
        '*, *::before, *::after': { animationDuration: '0.01ms !important', transitionDuration: '0.01ms !important', scrollBehavior: 'auto !important' },
      },
    } },
    MuiPaper: { defaultProps: { elevation: 0 }, styleOverrides: { rounded: { border: '1px solid #e2e9ef' } } },
    MuiCard: { styleOverrides: { root: { boxShadow: '0 3px 14px rgba(23,43,64,0.035)' } } },
    MuiButton: { defaultProps: { disableElevation: true }, styleOverrides: { root: { borderRadius: 9, minHeight: 40, paddingInline: 18 } } },
    MuiTextField: { defaultProps: { size: 'small' } },
    MuiOutlinedInput: { styleOverrides: { root: { backgroundColor: '#fff', borderRadius: 9 } } },
    MuiTableCell: { styleOverrides: {
      head: { background: '#f7f9fc', color: '#586b7d', fontSize: '0.75rem', fontWeight: 700, whiteSpace: 'nowrap', borderBottom: '1px solid #e2e9ef' },
      body: { fontSize: '0.85rem', borderBottom: '1px solid #edf1f5', paddingBlock: 17 },
    } },
    MuiTableRow: { styleOverrides: { root: { '&.MuiTableRow-hover:hover': { backgroundColor: '#f3fafa' } } } },
    MuiChip: { styleOverrides: { root: { fontWeight: 650, borderRadius: 7 }, sizeSmall: { height: 27 } } },
    MuiDialog: { styleOverrides: { paper: { borderRadius: 18 }, paperScrollPaper: { maxHeight: 'calc(100% - 32px)' } } },
    MuiDialogTitle: { styleOverrides: { root: { padding: '24px 24px 16px', fontWeight: 700 } } },
    MuiDialogActions: { styleOverrides: { root: { padding: '16px 24px', borderTop: '1px solid #e2e9ef' } } },
    MuiAlert: { styleOverrides: { root: { borderRadius: 10 } } },
  },
});

export default theme;

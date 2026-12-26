import React from 'react';
import { Stack, Typography } from '@mui/material';

export default function Brand({ compact = false }) {
  const size = compact ? 36 : 48;
  return <Stack direction="row" alignItems="center" spacing={1.25}>
    <img src="/logo.png" alt="" width={size} height={size} />
    <Typography sx={{ fontSize: compact ? 20 : { xs: 20, sm: 26 }, fontWeight: 700 }}>
      DyslexiaApp
    </Typography>
  </Stack>;
}

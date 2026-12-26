// Capturas paginadas del registro de ejecución; requiere Puppeteer.
const fs = require('node:fs');
const path = require('node:path');
const pp = require('puppeteer');
const dir = path.resolve(__dirname, '../pruebas');
const { casos } = require(path.join(dir, 'resultados.json'));
const out = path.join(dir, 'registro');
fs.mkdirSync(out, { recursive: true });

(async () => {
  const browser = await pp.launch({ executablePath: process.env.CHROME_BIN });
  try {
    const page = await browser.newPage();
    await page.setViewport({ width: 1100, height: 1500, deviceScaleFactor: 1.4 });
    const index = [];
    for (const prefix of new Set(casos.map(r => r[0].split('-')[0]))) {
      const group = casos.filter(r => r[0].startsWith(prefix + '-'));
      const count = Math.ceil(group.length / Math.ceil(group.length / 16));
      for (let i = 0; i < group.length; i += count) {
        const rows = group.slice(i, i + count);
        await page.setContent(`<meta charset="utf-8"><style>
          body{margin:0;color:#172d43;font:25px Arial}header{padding:18px;background:#16324a;color:white;font-weight:bold}
          section{display:grid;grid-template-columns:125px 1fr 126px;gap:12px;align-items:center;padding:12px 15px;border-bottom:1px solid #bcccdc}
          section:nth-child(odd){background:#eff5f8}small{display:block;color:#405e77;margin-bottom:4px}
          div{overflow-wrap:anywhere}b,strong{font-size:23px}strong{color:#006451}
        </style><main><header>DyslexiaApp &nbsp; / &nbsp; Registro de pruebas &nbsp; · &nbsp; 26 dic 2026 &nbsp; · &nbsp; a91569a</header></main>`);
        await page.evaluate(data => {
          for (const [id, file, name, status] of data) {
            const el = document.createElement('section');
            el.innerHTML = '<b></b><div><small></small></div><strong></strong>';
            el.querySelector('b').textContent = id;
            el.querySelector('small').textContent = file;
            el.querySelector('div').append(name);
            el.querySelector('strong').textContent = status;
            if (status !== 'Aprobada') el.querySelector('strong').style.color = '#933400';
            document.querySelector('main').append(el);
          }
        }, rows);
        const name = `${rows[0][0]}_${rows.at(-1)[0]}.png`;
        await (await page.$('main')).screenshot({ path: path.join(out, name) });
        index.push(name);
      }
    }
    fs.writeFileSync(path.join(out, 'indice.json'), JSON.stringify(index, null, 2));
    console.log(index.length, 'capturas del registro');
  } finally { await browser.close(); }
})().catch(e => { console.error(e); process.exitCode = 1; });

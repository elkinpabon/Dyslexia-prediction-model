// Captura los archivos fuente y las salidas conservadas con ajuste visual de líneas.
const fs = require('node:fs');
const path = require('node:path');
const pp = require('puppeteer');
const hl = require('highlight.js');
const out = path.resolve(__dirname, '../pruebas/codigo');
const root = path.resolve(__dirname, '../../v2.0');
const { casos } = require('../pruebas/resultados.json');
const files = ['components/Panel', 'features/learning/LearningDashboard', 'features/updates/ApkUpdates'];
const sources = [
  ['APP-029', 'dyslexia_app/test/dictation_evaluator_test.dart', 68, 75],
  ['API-060', 'web/backend/tests/test_learning.py', 148, 156],
  ['ML-008', 'ml/tests/test_ml_core.py', 44, 49],
];
for (const file of files) {
  const src = `web/frontend/src/${file}.test.js`;
  const lines = fs.readFileSync(path.join(root,src),'utf8').split(/\r?\n/);
  lines.forEach((line,i) => {
    if (!line.startsWith("test('")) return;
    const test = casos.find(r => r[1] === path.basename(src) && line.includes(r[2]));
    const end = lines.indexOf('});', i);
    if (!test || end < 0) throw Error(line);
    sources.push([test[0],src,i+1,end+1]);
  });
}
if (sources.length !== 14) throw Error('Revisar los intervalos de código.');
(async () => {
  const browser = await pp.launch({ executablePath:process.env.CHROME_BIN });
  try {
    const page = await browser.newPage();
    await page.setViewport({width:1170,height:1700,deviceScaleFactor:1.5});
    const css = fs.readFileSync(require.resolve('highlight.js/styles/github.css'),'utf8');
    for (const [key,src,start,end] of [...sources,['jest','jest.txt'],['android','android.txt']]) {
      const text = fs.readFileSync(path.join(start ? root : out,src),'utf8').trimEnd();
      const lang = {'.js':'javascript','.py':'python','.dart':'dart'}[path.extname(src)] || 'plaintext';
      const lines = start ? text.split(/\r?\n/).slice(start-1,end) : text.split(/\r?\n/);
      await page.setContent(`<meta charset="utf-8"><style>${css}
        body{margin:0;font:22px/1.33 Consolas,monospace;color:#132c40}header{background:#193752;color:white;padding:16px;font:bold 24px Arial}
        article{padding:14px;background:${start?'#f6f8fa':'#112537'};color:${start?'#132c40':'#edf5ff'}}
        section{display:flex}div{white-space:pre-wrap;overflow-wrap:anywhere;min-width:0}
        span.num{color:#52708a;min-width:54px;border-right:1px solid #bfd0db;margin-right:14px}
        .pass{color:#80edbd;font-weight:bold}</style>
        <main><header>${start ? key+' &nbsp; / &nbsp; '+src : key==='jest'?'Jest · salida de la ejecución con --verbose':'Android · extracto de integración'}</header><article>${
          lines.map((s,i)=>`<section class="${/^(PASS|Tests:|Test Suites:)/.test(s)?'pass':''}">${start?`<span class="num">${start+i}</span>`:''}<div>${hl.highlight(s,{language:lang}).value||' '}</div></section>`).join('')
        }</article></main>`);
      await (await page.$('main')).screenshot({path:path.join(out,key+'.png')});
    }
    fs.writeFileSync(path.join(out,'fuentes.json'),JSON.stringify(sources,null,2));
  } finally {await browser.close();}
})().catch(e => {console.error(e);process.exitCode=1;});

// Ouvre l'application livrée (maj.zip) dans un navigateur. Échoue à la moindre
// erreur de script ou si l'aperçu reste noir. Usage : node controle/apercu.js [fichier.zip]
const { chromium } = require('playwright');
const { execFileSync, spawn } = require('child_process');
const fs = require('fs'), os = require('os'), path = require('path');

(async () => {
  const zip = path.resolve(process.argv[2] || path.join(__dirname, '..', 'maj.zip'));
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'mtv-'));
  execFileSync('python3', ['-m', 'zipfile', '-e', zip, path.join(tmp, 'app')]);
  const port = 8799;
  // aucun appareil, aucun réseau : tout pointe vers cet ordinateur
  const app = spawn('python3', [path.join(tmp, 'app', 'appli.py')], {
    stdio: 'ignore',
    env: { ...process.env, TV_PORT: String(port), TV_DONNEES: tmp, TV_SANS_NAVIGATEUR: '1', TV_SANS_PIP: '1',
      TV_ADB: '/bin/true', TV_VOISINS: '192.0.2.1', TV_PAUSE: '0', TV_GOVEE: '127.0.0.1', TV_WIZ: '127.0.0.1',
      TV_YEELIGHT: '127.0.0.1', TV_MDNS: '127.0.0.1', TV_MDNS_PORT: '9', TV_MAJ_URL: 'http://127.0.0.1:9/',
      TV_TELECHARGEMENTS: tmp, PYTHONDONTWRITEBYTECODE: '1' },
  });
  let navigateur, erreurs = [];
  try {
    await new Promise(ok => setTimeout(ok, 1500));
    navigateur = await chromium.launch();
    const page = await navigateur.newPage();
    await page.route(/^https?:\/\/(?!127\.0\.0\.1)/, r => r.abort());
    page.on('pageerror', e => erreurs.push('erreur de script : ' + e.message));
    await page.goto(`http://127.0.0.1:${port}/`);
    await page.waitForTimeout(12000);
    const clair = await page.evaluate(() => {
      const c = document.getElementById('c');
      const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data;
      let n = 0, total = 0;
      for (let i = 0; i < d.length; i += 4000) { total++; if (d[i + 3] && d[i] + d[i + 1] + d[i + 2] > 60) n++; }
      return n / total;
    });
    if (clair < 0.5) erreurs.push(`aperçu noir (${Math.round(clair * 100)} % de points clairs)`);
  } finally {
    if (navigateur) await navigateur.close();
    app.kill();
    fs.rmSync(tmp, { recursive: true, force: true });
  }
  console.log(erreurs.length ? 'ÉCHEC\n' + erreurs.join('\n') : 'OK');
  process.exit(erreurs.length ? 1 : 0);
})();

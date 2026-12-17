import fs from 'node:fs';
import crypto from 'node:crypto';
import {spawn} from 'node:child_process';

const base = 'https://archive.openwrt.org/releases/19.07.10/packages/arm_cortex-a7_neon-vfpv4';
const catalog = new Map();
for (const feed of ['base', 'luci']) {
  const text = fs.readFileSync(`research/package-indexes/${feed}.txt`, 'utf8');
  for (const block of text.split(/\n\n/)) {
    const fields = Object.fromEntries(block.split('\n').filter(l => /^\S[^:]*: /.test(l)).map(l => {
      const pos = l.indexOf(': '); return [l.slice(0, pos), l.slice(pos + 2)];
    }));
    if (fields.Package) catalog.set(fields.Package, {...fields, feed});
  }
}
const names = [
  'luci-base', 'luci-lib-nixio', 'luci-lib-ip', 'luci-lib-jsonc',
  'luci-mod-admin-full', 'luci-mod-status', 'luci-mod-network', 'luci-mod-system',
  'luci-theme-bootstrap', 'liblucihttp-lua', 'liblucihttp0', 'libubus-lua',
  'unshare', 'uhttpd', 'uhttpd-mod-ubus', 'libubox20191228', 'libubus20210603',
  'libblobmsg-json', 'libjson-c2', 'libjson-script', 'libuci20130104', 'libuci-lua', 'libnl-tiny'
];
const manifest = [];
async function download(name) {
  const entry = catalog.get(name);
  if (!entry) throw new Error(`Package not in official indexes: ${name}`);
  const url = `${base}/${entry.feed}/${entry.Filename}`;
  const path = `research/packages/${entry.Filename}`;
  if (!fs.existsSync(path)) {
    await new Promise((resolve, reject) => {
      const child = spawn('curl.exe', ['-fLsS', '--retry', '2', '--max-time', '60', url, '-o', path], {stdio: ['ignore', 'ignore', 'pipe']});
      let error = ''; child.stderr.on('data', b => error += b);
      child.on('error', reject);
      child.on('close', code => code === 0 ? resolve() : reject(new Error(`${name}: ${error}`)));
    });
  }
  const sha256 = crypto.createHash('sha256').update(fs.readFileSync(path)).digest('hex');
  if (sha256 !== entry.SHA256sum) throw new Error(`Checksum mismatch: ${name}`);
  manifest.push({name, version:entry.Version, file:entry.Filename, url, sha256, bytes:fs.statSync(path).size});
  console.log(`${name}: verified (${fs.statSync(path).size} bytes)`);
}
for (let i = 0; i < names.length; i += 4) await Promise.all(names.slice(i, i + 4).map(download));
manifest.sort((a,b) => a.name.localeCompare(b.name));
fs.writeFileSync('research/packages/manifest.json', JSON.stringify(manifest, null, 2) + '\n');
console.log(`Verified ${manifest.length} packages`);

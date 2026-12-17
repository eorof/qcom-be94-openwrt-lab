import fs from 'node:fs';
import crypto from 'node:crypto';
import zlib from 'node:zlib';
import path from 'node:path';
import {spawnSync} from 'node:child_process';

const names = new Set(['etc/config/network','etc/config/wireless','etc/config/firewall','etc/config/system','etc/config/dropbear']);
const persistentSsh = process.argv.includes('--persistent-ssh');
const original = new Map();
const tar = zlib.gunzipSync(fs.readFileSync('private/factory-config-original.tar.gz'));
for (let pos=0; pos+512<=tar.length;) {
  const header = tar.subarray(pos,pos+512);
  const name = header.subarray(0,100).toString().replace(/\0.*$/s,'');
  const size = parseInt(header.subarray(124,136).toString().replace(/\0.*$/s,'').trim() || '0',8);
  if (!name) break;
  if (names.has(name)) original.set('/'+name, crypto.createHash('sha256').update(tar.subarray(pos+512,pos+512+size)).digest('hex'));
  pos += 512 + Math.ceil(size/512)*512;
}
if (original.size !== names.size) throw new Error('Expected configuration file missing from original backup');
const result = spawnSync('ssh.exe', ['-T','-p','2222','-i',path.resolve('private/router_rsa'),
  '-o','IdentitiesOnly=yes','-o','BatchMode=yes','-o','StrictHostKeyChecking=yes',
  '-o',`UserKnownHostsFile=${path.resolve('private/known_hosts')}`,
  '-o','HostKeyAlgorithms=+ssh-rsa','-o','PubkeyAcceptedAlgorithms=+ssh-rsa',
  'root@192.168.0.1','sha256sum '+[...original.keys()].join(' ')],{encoding:'utf8'});
if (result.status !== 0) throw new Error(result.stderr);
const checks = result.stdout.trim().split('\n').map(line => {
  const [_,actual,file] = line.match(/^([a-f0-9]{64})\s+(.+)$/);
  const check = {file,unchanged:actual === original.get(file),sha256:actual};
  if (persistentSsh && file === '/etc/config/dropbear') {
    const prepare = fs.readFileSync('scripts/persistence/prepare.sh','utf8');
    const desired = prepare.match(/cat >"\$STAGE\/upper\/etc\/config\/dropbear" <<'EOF'\n([\s\S]*?)\nEOF/)[1]+'\n';
    check.matchesRequestedPersistentSshConfig = actual === crypto.createHash('sha256').update(desired).digest('hex');
  }
  return check;
});
fs.writeFileSync('research/config-verification.json',JSON.stringify(checks,null,2)+'\n');
console.log(JSON.stringify(checks,null,2));
if (checks.length !== names.size || checks.some(c=>!c.unchanged && !c.matchesRequestedPersistentSshConfig)) process.exitCode=1;

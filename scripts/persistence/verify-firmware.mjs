import fs from 'node:fs';
import crypto from 'node:crypto';
import path from 'node:path';
import {spawnSync} from 'node:child_process';

// Reconstruct the read-only firmware volumes from the pre-rename UBI backup.
// Compare logical image bytes, excluding UBI allocation/name metadata.
const image = fs.readFileSync('private/rootfs-ubi.before-rename.bin');
const pebSize = 131072;
const versions = new Map();
for (let offset=0;offset+pebSize<=image.length;offset+=pebSize) {
 if (image.readUInt32BE(offset) !== 0x55424923) continue;
 const vidOffset = image.readUInt32BE(offset+16);
 const dataOffset = image.readUInt32BE(offset+20);
 const vid = offset+vidOffset;
 if (image.readUInt32BE(vid) !== 0x55424921) continue;
 const volume = image.readUInt32BE(vid+8), lnum=image.readUInt32BE(vid+12);
 if (volume > 2) continue;
 const seq=image.readBigUInt64BE(vid+40);
 const size=image[vid+5] === 2 ? image.readUInt32BE(vid+20) : pebSize-dataOffset-image.readUInt32BE(vid+28);
 const key=`${volume}:${lnum}`;
 if (!versions.has(key) || versions.get(key).seq < seq) {
  versions.set(key,{seq,bytes:image.subarray(offset+dataOffset,offset+dataOffset+size)});
 }
}
const targets=[{volume:0,name:'wifi_fw',bytes:8550400,mtd:24},{volume:1,name:'kernel',bytes:4236708,mtd:25},{volume:2,name:'ubi_rootfs',bytes:23871488,mtd:26}];
const expected=targets.map(target=>{
 const buffers=[];
 for(let lnum=0,remaining=target.bytes;remaining>0;lnum++) {
  const block=versions.get(`${target.volume}:${lnum}`);
  const bytes=block?.bytes ?? Buffer.alloc(126976,255);
  const part=bytes.subarray(0,Math.min(bytes.length,remaining));
  if (!part.length) throw new Error('Empty block in firmware backup');
  buffers.push(part); remaining-=part.length;
 }
 return {...target,sha256:crypto.createHash('sha256').update(Buffer.concat(buffers)).digest('hex')};
});
const result=spawnSync('ssh.exe',['-T','-p','2222','-i',path.resolve('private/router_rsa'),
 '-o','IdentitiesOnly=yes','-o','BatchMode=yes','-o','StrictHostKeyChecking=yes',
 '-o',`UserKnownHostsFile=${path.resolve('private/known_hosts')}`,
 '-o','HostKeyAlgorithms=+ssh-rsa','-o','PubkeyAcceptedAlgorithms=+ssh-rsa',
 '-o','ConnectTimeout=5','root@192.168.0.1','sha256sum '+targets.map(t=>`/dev/mtd${t.mtd}`).join(' ')],{encoding:'utf8'});
if(result.status!==0) throw new Error(result.stderr);
const actual=new Map(result.stdout.trim().split('\n').map(line=>{const [,hash,file]=line.match(/^(\w+)\s+(.+)$/);return[file,hash]}));
const checks=expected.map(target=>({...target,unchanged:actual.get(`/dev/mtd${target.mtd}`)===target.sha256}));
fs.writeFileSync('research/persistence/firmware-verification.json',JSON.stringify(checks,null,2)+'\n');
console.log(JSON.stringify(checks,null,2));
if(checks.some(c=>!c.unchanged)) process.exitCode=1;

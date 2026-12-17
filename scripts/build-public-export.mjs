import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';

// fileURLToPath handles Windows drive letters and paths containing spaces.
const repository = fileURLToPath(new URL('../', import.meta.url));
process.chdir(repository);
const git = args => execFileSync('git',args,{encoding:'utf8',maxBuffer:8*1024*1024});
const allowed = ['.gitattributes','.gitignore','README.md','docs','scripts','templates'];
const files = git(['ls-tree','-r','--name-only','HEAD','--',...allowed]).trim().split('\n').filter(Boolean);
const sourceTypes = /(?:\.(?:md|json|ps1|mjs|js|sh|lua|py|example)|\/\.gitignore|\/\.gitattributes)$/;
const privateHeader = new RegExp('-{5}BEGIN(?: [A-Z0-9]+)* PRIVATE KEY-{5}');
const realPublicKey = /ssh-(?:rsa|ed25519) [A-Za-z0-9+/]{80,}/;
const macPattern = /\b(?:[a-f0-9]{2}:){5}[a-f0-9]{2}\b/gi;
const exampleMacs = new Set(['00:00:00:00:00:00','aa:bb:cc:dd:ee:ff']);
const contents = new Map();
for(const file of files) {
 if(!allowed.some(p=>file===p || file.startsWith(p+'/'))) throw new Error('Unexpected export path: '+file);
 if(!['.gitattributes','.gitignore'].includes(file) && !sourceTypes.test(file)) throw new Error('Non-source file excluded from export: '+file);
 const text=git(['show','HEAD:'+file]);
 if(text.includes('\0') || privateHeader.test(text) || realPublicKey.test(text)) throw new Error('Key/binary content requires review: '+file);
 for(const match of text.matchAll(macPattern)) if(!exampleMacs.has(match[0].toLowerCase())) throw new Error('Device identifier requires review: '+file);
 contents.set(file,execFileSync('git',['show','HEAD:'+file],{maxBuffer:8*1024*1024}));
}
const destination = path.resolve('dist');
fs.mkdirSync(destination,{recursive:true});
// Keep historical exports intact and refuse to overwrite an existing folder.
const folder = path.join(destination,'qcom-be94-openwrt-lab-public');
fs.mkdirSync(folder);
const entries=[];
for(const [file,bytes] of contents) {
 const target=path.join(folder,...file.split('/'));
 fs.mkdirSync(path.dirname(target),{recursive:true});
 fs.writeFileSync(target,bytes);
 entries.push({path:file,bytes:bytes.length,sha256:crypto.createHash('sha256').update(bytes).digest('hex')});
}
const manifest={project:'qcom-be94-openwrt-lab',commit:git(['rev-parse','HEAD']).trim(),format:'Source-only public folder; not a flashable or restore-ready backup',containsDeviceBackup:false,containsPrivateKeys:false,sourceFiles:files.length,folder:path.basename(folder),files:entries};
fs.writeFileSync(path.join(destination,'qcom-be94-openwrt-lab-public.manifest.json'),JSON.stringify(manifest,null,2)+'\n');
fs.writeFileSync(path.join(destination,'qcom-be94-openwrt-lab-public.sha256'),entries.map(e=>e.sha256+'  '+e.path).join('\n')+'\n');
console.log(JSON.stringify(manifest,null,2));

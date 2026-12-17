import fs from 'node:fs';
import crypto from 'node:crypto';
import zlib from 'node:zlib';

const input = process.argv[2] ?? 'private/factory-config-original.bin';
const output = process.argv[3] ?? 'private/factory-config-original.tar.gz';
const raw = fs.readFileSync(input);
if (raw.subarray(0, 8).toString() !== 'Salted__') throw new Error('Not an OpenSSL salted backup');
const js = fs.readFileSync('research/vendor-backup.js', 'utf8');
const passwordText = js.match(/firm_version=='0201'.*?'-k','([^']+)'/s)?.[1];
if (!passwordText) throw new Error('Cannot identify the I-O DATA backup key in the downloaded UI code');
const password = Buffer.from(passwordText);
const salt = raw.subarray(8, 16);
for (const digest of ['md5', 'sha256']) {
  try {
    let previous = Buffer.alloc(0);
    let derived = Buffer.alloc(0);
    while (derived.length < 32) {
      previous = crypto.createHash(digest).update(Buffer.concat([previous, password, salt])).digest();
      derived = Buffer.concat([derived, previous]);
    }
    const cipher = crypto.createDecipheriv('aes-128-cbc', derived.subarray(0, 16), derived.subarray(16, 32));
    const plain = Buffer.concat([cipher.update(raw.subarray(16)), cipher.final()]);
    const tar = zlib.gunzipSync(plain);
    if (tar.length % 512) throw new Error('Unexpected tar length');
    fs.writeFileSync(output, plain);
    console.log(JSON.stringify({format: 'OpenSSL Salted__ AES-128-CBC', digest, encryptedBytes: raw.length, gzipBytes: plain.length, tarBytes: tar.length, output}, null, 2));
    process.exit(0);
  } catch (error) {
    console.log(`${digest}: ${error.code ?? error.message}`);
  }
}
throw new Error('Backup decryption failed');

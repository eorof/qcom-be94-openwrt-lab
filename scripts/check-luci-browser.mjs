import fs from 'node:fs';
import path from 'node:path';
import {spawn} from 'node:child_process';

const delay = ms => new Promise(resolve => setTimeout(resolve, ms));
const profile = path.resolve(`private/edge-check-profile-${process.pid}`);
const child = spawn('C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe', [
  '--headless=new', '--disable-gpu', '--no-first-run', '--no-default-browser-check',
  '--no-proxy-server', '--remote-debugging-port=0', `--user-data-dir=${profile}`, 'about:blank'
], {stdio:'ignore', windowsHide:true});
let ws;
let id = 0;
const pending = new Map();
const failures = [];
const checkWifi = process.argv.includes('--wifi-check');
let wifiResponses = 0;
function call(method, params = {}) {
  return new Promise((resolve, reject) => {
    const next = ++id;
    const timeout = setTimeout(() => { pending.delete(next); reject(new Error(`CDP timeout: ${method}`)); }, 20000);
    pending.set(next, {resolve, reject, timeout});
    ws.send(JSON.stringify({id:next, method, params}));
  });
}
try {
  const portFile = path.join(profile, 'DevToolsActivePort');
  let port;
  for (let i=0; i<150; i++) {
    if (fs.existsSync(portFile)) { port = fs.readFileSync(portFile, 'utf8').split('\n')[0]; break; }
    await delay(100);
  }
  if (!port) throw new Error('Headless browser did not start');
  const targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
  const target = targets.find(t=>t.type === 'page');
  ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((resolve,reject) => { ws.addEventListener('open',resolve,{once:true}); ws.addEventListener('error',reject,{once:true}); });
  ws.addEventListener('message', event => {
    const message = JSON.parse(event.data);
    if (message.id) {
      const p = pending.get(message.id);
      if (p) { clearTimeout(p.timeout); pending.delete(message.id); message.error ? p.reject(new Error(JSON.stringify(message.error))) : p.resolve(message.result); }
    } else if (message.method === 'Network.responseReceived' && message.params.response.url.includes('/admin/status/qsdk_wifi')) {
      if (message.params.response.status === 200) wifiResponses++;
    } else if (message.method === 'Runtime.exceptionThrown') {
      failures.push(message.params.exceptionDetails.exception?.description ?? message.params.exceptionDetails.text);
    } else if (message.method === 'Network.loadingFailed') {
      failures.push(`Network: ${message.params.errorText}`);
    }
  });
  await call('Page.enable'); await call('Runtime.enable'); await call('Network.enable');
  await call('Emulation.setDeviceMetricsOverride', {width:1440,height:1100,deviceScaleFactor:1,mobile:false});
  const cookieText = fs.readFileSync(path.join(process.env.TEMP, 'codex-luci-ram.cookies'), 'utf8');
  for (const line of cookieText.split(/\r?\n/)) {
    const fields = line.replace(/^#HttpOnly_/, '').split('\t');
    if (fields.length === 7 && fields[5] === 'sysauth_codex') {
      await call('Network.setCookie', {name:fields[5],value:fields[6],url:'http://192.168.0.1:8080/',httpOnly:true});
    }
  }
  await call('Page.navigate', {url:'http://192.168.0.1:8080/cgi-bin/luci/admin/status/overview'});
  let body = '';
  for (let i=0; i<30; i++) {
    await delay(500);
    const result = await call('Runtime.evaluate', {expression:'document.body ? document.body.innerText : ""',returnByValue:true});
    body = result.result.value ?? '';
    if (i>=5 && (!checkWifi || wifiResponses>=2) && /Local Time|Memory|RPCError|TypeError|ReferenceError/.test(body) && !/Collecting data|Loading view/.test(body)) break;
  }
  if (checkWifi) {
    const state = await call('Runtime.evaluate', {expression:`(async () => {
      const live = await (await fetch('/cgi-bin/luci/admin/status/qsdk_wifi')).json();
      return {live:live.radios.map(r=>({name:r.name,channel:String(r.channel)})),
        cards:Array.from(document.querySelectorAll('.qsdk-radio-status [data-radio]')).map(n=>({name:n.dataset.radio,channel:n.dataset.channel})),
        legacyCards:document.querySelectorAll('.network-status-table .ifacebox').length};
    })()`,returnByValue:true,awaitPromise:true});
    const checked = state.result.value;
    if (!checked || checked.cards.length !== 3 || JSON.stringify(checked.cards) !== JSON.stringify(checked.live) || checked.legacyCards !== 0 || wifiResponses<2 || failures.length) {
      throw new Error('Wi-Fi browser check failed: '+JSON.stringify({checked,wifiResponses,failures}));
    }
    fs.writeFileSync('research/wifi-status/browser-verification.json',JSON.stringify({...checked,wifiResponses,failures},null,2)+'\n');
    console.log(JSON.stringify({wifiVerification:checked,automaticRefreshVerified:wifiResponses>=2},null,2));
    const bounds = await call('Runtime.evaluate',{expression:`(() => {const r=document.querySelector('.qsdk-radio-status').getBoundingClientRect();return {x:r.x+scrollX,y:r.y+scrollY,width:r.width,height:r.height,scale:1};})()`,returnByValue:true});
    const wifiShot = await call('Page.captureScreenshot',{format:'png',captureBeyondViewport:true,clip:bounds.result.value});
    fs.writeFileSync('private/luci-wifi-status.png',Buffer.from(wifiShot.data,'base64'));
  }
  fs.writeFileSync('private/luci-browser-status.txt', body);
  const screenshot = await call('Page.captureScreenshot', {format:'png',captureBeyondViewport:true});
  fs.writeFileSync('private/luci-standard-overview.png', Buffer.from(screenshot.data,'base64'));
  fs.writeFileSync('private/luci-browser-errors.json', JSON.stringify(failures,null,2));
  console.log(JSON.stringify({body:body.slice(0,6500),failures,screenshot:path.resolve('private/luci-standard-overview.png')},null,2));
  const html = await call('Runtime.evaluate', {expression:'document.documentElement.outerHTML',returnByValue:true});
  fs.writeFileSync('private/luci-browser-dom.html', html.result.value);
  // Verify the factory UI separately, without starting its WAN auto wizard.
  await call('Page.addScriptToEvaluateOnNewDocument', {source:"if(location.origin === 'http://192.168.0.1') localStorage.setItem('isRedirect','1');"});
  const factoryCookies = fs.readFileSync(path.join(process.env.TEMP, 'codex-router-session.cookies'), 'utf8');
  for (const line of factoryCookies.split(/\r?\n/)) {
    const fields = line.replace(/^#HttpOnly_/, '').split('\t');
    if (fields.length === 7 && fields[5] === 'sysauth') {
      await call('Network.setCookie', {name:fields[5],value:fields[6],url:'http://192.168.0.1/',httpOnly:true});
    }
  }
  await call('Page.navigate', {url:'http://192.168.0.1/cgi-bin/luci/admin/status'});
  let factoryBody = '';
  for (let i=0; i<30; i++) {
    await delay(500);
    const result = await call('Runtime.evaluate', {expression:'document.body ? document.body.innerText : ""',returnByValue:true});
    factoryBody = result.result.value ?? '';
    if (factoryBody.includes('1.1.1')) break;
  }
  fs.writeFileSync('private/factory-browser-status.txt', factoryBody);
  const factoryShot = await call('Page.captureScreenshot', {format:'png',captureBeyondViewport:true});
  fs.writeFileSync('private/factory-overview.png', Buffer.from(factoryShot.data,'base64'));
  console.log(JSON.stringify({factoryAuthenticated:factoryBody.includes('1.1.1'),factoryBody:factoryBody.slice(-2200),allBrowserFailures:failures},null,2));
  await call('Browser.close');
} finally {
  ws?.close();
  child.kill();
}

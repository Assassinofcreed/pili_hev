'use strict';

const crypto = require('crypto');
const fs = require('fs');
const http = require('http');
const path = require('path');
const { spawn } = require('child_process');

const [apkPath, cloudflaredPath] = process.argv.slice(2);
if (!apkPath || !cloudflaredPath) {
  throw new Error('Usage: node transfer_once.js <apk> <cloudflared>');
}

const apkStat = fs.statSync(apkPath);
if (!apkStat.isFile()) {
  throw new Error('APK path is not a file');
}
if (!fs.statSync(cloudflaredPath).isFile()) {
  throw new Error('cloudflared path is not a file');
}

const filename = path.basename(apkPath);
const sha256 = crypto
  .createHash('sha256')
  .update(fs.readFileSync(apkPath))
  .digest('hex');
const token = crypto.randomBytes(32).toString('hex');
const landingPath = `/${token}`;
const downloadPath = `${landingPath}/download`;
const lifetimeMs = 15 * 60 * 1000;

let active = false;
let completed = false;
let publicOrigin = null;
let tunnel = null;
let shuttingDown = false;
let startupTimer = null;
let expiryTimer = null;

function sendText(response, status, text) {
  const body = Buffer.from(text, 'utf8');
  response.writeHead(status, {
    'Cache-Control': 'no-store, private',
    'Content-Length': body.length,
    'Content-Type': 'text/plain; charset=utf-8',
    Pragma: 'no-cache',
    'X-Content-Type-Options': 'nosniff',
  });
  response.end(body);
}

function landingPage() {
  const sizeMiB = (apkStat.size / 1024 / 1024).toFixed(2);
  return `<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>PiliPlus Liquid 临时下载</title>
  <style>
    body { font-family: system-ui, sans-serif; margin: 0; padding: 24px; background: #101114; color: #f4f4f5; }
    main { max-width: 620px; margin: 8vh auto; padding: 24px; border: 1px solid #3f4148; border-radius: 20px; background: #1a1b20; }
    h1 { font-size: 1.45rem; margin-top: 0; }
    p { line-height: 1.55; overflow-wrap: anywhere; }
    code { font-size: .78rem; color: #c8c9d0; }
    button { width: 100%; margin-top: 12px; padding: 14px; border: 0; border-radius: 999px; color: #08131a; background: #8bd5ff; font-size: 1rem; font-weight: 700; }
    .note { color: #b8bac3; font-size: .9rem; }
  </style>
</head>
<body>
  <main>
    <h1>PiliPlus Liquid APK</h1>
    <p>${filename}<br>${sizeMiB} MiB</p>
    <p class="note">链接只允许一次完整下载，并会在 15 分钟后关闭。请点击一次后等待下载完成。</p>
    <form method="post" action="${downloadPath}">
      <button type="submit">下载 APK</button>
    </form>
    <p class="note">SHA-256<br><code>${sha256}</code></p>
  </main>
</body>
</html>`;
}

function shutdown(reason, exitCode = 0) {
  if (shuttingDown) return;
  shuttingDown = true;
  if (startupTimer) clearTimeout(startupTimer);
  if (expiryTimer) clearTimeout(expiryTimer);
  process.stdout.write(`TRANSFER_CLOSED ${reason}\n`);
  server.close(() => {});
  if (tunnel && !tunnel.killed) {
    tunnel.kill('SIGTERM');
  }
  setTimeout(() => process.exit(exitCode), 1500).unref();
}

const server = http.createServer((request, response) => {
  const requestPath = new URL(request.url, 'http://127.0.0.1').pathname;

  if (requestPath === landingPath && (request.method === 'GET' || request.method === 'HEAD')) {
    if (completed) {
      sendText(response, 410, '下载链接已使用。');
      return;
    }
    const body = Buffer.from(landingPage(), 'utf8');
    response.writeHead(200, {
      'Cache-Control': 'no-store, private',
      'Content-Length': body.length,
      'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
      'Content-Type': 'text/html; charset=utf-8',
      Pragma: 'no-cache',
      'Referrer-Policy': 'no-referrer',
      'X-Content-Type-Options': 'nosniff',
      'X-Frame-Options': 'DENY',
    });
    response.end(request.method === 'HEAD' ? undefined : body);
    return;
  }

  if (requestPath !== downloadPath || request.method !== 'POST') {
    sendText(response, 404, 'Not found');
    return;
  }

  if (completed) {
    sendText(response, 410, '下载链接已使用。');
    return;
  }
  if (active) {
    sendText(response, 409, '下载已经开始，请等待。');
    return;
  }

  active = true;
  const stream = fs.createReadStream(apkPath);
  response.writeHead(200, {
    'Accept-Ranges': 'none',
    'Cache-Control': 'no-store, private',
    'Content-Disposition': `attachment; filename="${filename}"`,
    'Content-Length': apkStat.size,
    'Content-Type': 'application/vnd.android.package-archive',
    Pragma: 'no-cache',
    'X-Content-Type-Options': 'nosniff',
  });

  stream.on('error', (error) => {
    active = false;
    process.stderr.write(`FILE_ERROR ${error.message}\n`);
    if (!response.headersSent) sendText(response, 500, '读取文件失败。');
    else response.destroy(error);
  });

  response.on('finish', () => {
    active = false;
    completed = true;
    process.stdout.write('DOWNLOAD_COMPLETED\n');
    setTimeout(() => shutdown('download-completed'), 3000).unref();
  });

  response.on('close', () => {
    if (!response.writableFinished) {
      active = false;
      stream.destroy();
      process.stdout.write('DOWNLOAD_ABORTED_RETRY_ALLOWED\n');
    }
  });

  stream.pipe(response);
});

server.keepAliveTimeout = 5000;
server.requestTimeout = 10 * 60 * 1000;

server.listen(0, '127.0.0.1', () => {
  const address = server.address();
  process.stdout.write(`LOCAL_READY ${address.port}\n`);

  tunnel = spawn(
    cloudflaredPath,
    [
      'tunnel',
      '--url',
      `http://127.0.0.1:${address.port}`,
      '--no-autoupdate',
      '--loglevel',
      'info',
    ],
    { windowsHide: true, stdio: ['ignore', 'pipe', 'pipe'] },
  );

  let logTail = '';
  const inspectTunnelOutput = (chunk) => {
    logTail = (logTail + chunk.toString('utf8')).slice(-24000);
    if (publicOrigin) return;
    const match = logTail.match(/https:\/\/[a-z0-9-]+\.trycloudflare\.com/i);
    if (!match) return;

    publicOrigin = match[0];
    if (startupTimer) clearTimeout(startupTimer);
    const expiresAt = new Date(Date.now() + lifetimeMs).toISOString();
    process.stdout.write(
      `TRANSFER_READY ${JSON.stringify({
        url: `${publicOrigin}${landingPath}`,
        filename,
        bytes: apkStat.size,
        sha256,
        expiresAt,
      })}\n`,
    );
    expiryTimer = setTimeout(() => shutdown('expired'), lifetimeMs);
  };

  tunnel.stdout.on('data', inspectTunnelOutput);
  tunnel.stderr.on('data', inspectTunnelOutput);
  tunnel.on('error', (error) => {
    process.stderr.write(`TUNNEL_ERROR ${error.message}\n`);
    shutdown('tunnel-error', 1);
  });
  tunnel.on('exit', (code) => {
    if (!shuttingDown) {
      process.stderr.write(`TUNNEL_EXIT ${code}\n`);
      shutdown('tunnel-exited', 1);
    }
  });

  startupTimer = setTimeout(() => shutdown('tunnel-start-timeout', 1), 90000);
});

server.on('error', (error) => {
  process.stderr.write(`SERVER_ERROR ${error.message}\n`);
  shutdown('server-error', 1);
});

process.on('SIGINT', () => shutdown('interrupted'));
process.on('SIGTERM', () => shutdown('terminated'));

'use strict';
/**
 * Harness Kit —— 通用控制台服务端
 * Node 18+ / 仅内置模块 / 配置驱动（读 ../config.json）
 */
const http = require('http');
const fs = require('fs');
const path = require('path');
const { execFile } = require('child_process');

const HARNESS = path.resolve(__dirname, '..');
let cfg = {};
try { cfg = JSON.parse(fs.readFileSync(path.join(HARNESS, 'config.json'), 'utf8')); }
catch (e) { console.warn('读取 config.json 失败，用默认值:', e.message); }
const PORT = Number(cfg.console_port) || 4788;

// 查找可执行文件（不写死盘符/用户名）
function findCmd(name) {
  const exe = process.platform === 'win32' ? name + '.exe' : name;
  if (process.env.PATH) {
    for (const dir of process.env.PATH.split(path.delimiter)) {
      const p = path.join(dir, exe);
      try { if (fs.existsSync(p)) return p; } catch (_) {}
    }
  }
  if (process.platform === 'win32') {
    const pf = process.env['ProgramFiles'] || 'C:\\Program Files';
    const guesses = name === 'git'
      ? [path.join(pf, 'Git', 'cmd', 'git.exe')]
      : [path.join(pf, 'GitHub CLI', 'gh.exe')];
    for (const g of guesses) { try { if (fs.existsSync(g)) return g; } catch (_) {} }
  }
  return name;
}
const GIT = findCmd('git');
const GH = findCmd('gh');

function childEnv() {
  const e = Object.assign({}, process.env);
  if (cfg.github_proxy) { e.HTTPS_PROXY = cfg.github_proxy; e.HTTP_PROXY = cfg.github_proxy; }
  return e;
}

function sendJson(res, code, obj) {
  res.writeHead(code, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type',
    'Access-Control-Allow-Methods': 'GET,POST,OPTIONS'
  });
  res.end(JSON.stringify(obj));
}

function serveStatic(res, file, type) {
  try {
    const buf = fs.readFileSync(path.join(__dirname, file));
    res.writeHead(200, { 'Content-Type': type });
    res.end(buf);
  } catch (e) {
    res.writeHead(404); res.end('not found');
  }
}

// 解析 REPO-REGISTRY.md：按 | 分列，去反引号，跳过表头/分隔行
function parseRegistry() {
  const file = path.join(HARNESS, 'REPO-REGISTRY.md');
  if (!fs.existsSync(file)) return [];
  const clean = (s) => (s || '').trim().replace(/^`|`$/g, '');
  return fs.readFileSync(file, 'utf8').split(/\r?\n/)
    .filter((l) => l.trim().startsWith('|'))
    .map((l) => l.split('|').slice(1, -1).map(clean))
    .filter((c) => c.length >= 4 && c[0] && c[0] !== '项目名' &&
      !/^[-:]+$/.test(c[0]) && !c[0].startsWith('_'))
    .map((c) => ({ name: c[0], repo: c[1], path: c[2], status: c[3], note: c[4] || '' }));
}

const server = http.createServer((req, res) => {
  const url = req.url.split('?')[0];
  if (req.method === 'OPTIONS') return sendJson(res, 200, {});

  if (req.method === 'GET') {
    if (url === '/' || url === '/index.html') return serveStatic(res, 'index.html', 'text/html; charset=utf-8');
    if (url === '/style.css') return serveStatic(res, 'style.css', 'text/css; charset=utf-8');
    if (url === '/app.js') return serveStatic(res, 'app.js', 'application/javascript; charset=utf-8');
    if (url === '/api/state') {
      return sendJson(res, 200, {
        hub: cfg.hub_repo || 'harness',
        owner: cfg.owner || '',
        projects: parseRegistry()
      });
    }
    return sendJson(res, 404, { ok: false, error: 'not found' });
  }

  if (req.method === 'POST' && url === '/api/action') {
    let body = '';
    req.on('data', (c) => body += c);
    req.on('end', () => {
      let data;
      try { data = JSON.parse(body || '{}'); }
      catch (e) { return sendJson(res, 400, { ok: false, error: 'bad json' }); }
      const { action, arg, msg } = data;
      const allow = { pull: 1, push: 1, new: 1, clone: 1 };
      if (!allow[action]) return sendJson(res, 400, { ok: false, error: 'action not allowed' });

      let args;
      let cwd = HARNESS;
      if (action === 'pull') args = ['pull', 'origin', 'main'];
      else if (action === 'push') {
        args = ['add', '-A'];
        // 先 add+commit 再 push（串成一条 shell 由 git -c 不便，改用两阶段）
        const run = (a, cb) => execFile(GIT, a, { cwd, env: childEnv(), timeout: 120000 }, cb);
        return run(args, (e1, o1, er1) => {
          if (e1) return sendJson(res, 200, { ok: false, lines: ['add 失败: ' + (er1 || e1.message)] });
          return run(['commit', '-m', msg || 'update via console'], (e2, o2, er2) => {
            const c1 = (o1 || '') + (er1 || '');
            const c2 = (e2 && /nothing to commit/.test((er2 || '') + (o2 || ''))) ? '（无改动可提交）' : (o2 || '') + (er2 || '');
            return run(['push', 'origin', 'main'], (e3, o3, er3) => {
              const c3 = (o3 || '') + (er3 || '');
              sendJson(res, 200, { ok: !e3, lines: [c1, c2, c3].filter(Boolean) });
            });
          });
        });
      }
      else if (action === 'new') {
        cwd = HARNESS;
        return execFile(process.platform === 'win32' ? 'powershell' : 'pwsh',
          ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', path.join(HARNESS, 'new-project.ps1'),
           '-Name', arg || 'newproj', '-Desc', msg || ''],
          { cwd, env: childEnv(), timeout: 300000 }, (e, o, er) => {
            sendJson(res, 200, { ok: !e, lines: [((o || '') + (er || '')).trim()] });
          });
      }
      else if (action === 'clone') {
        if (!arg) return sendJson(res, 400, { ok: false, error: 'clone 需要 URL' });
        args = ['clone', arg];
      }

      execFile(GIT, args, { cwd, env: childEnv(), timeout: 180000 }, (e, o, er) => {
        const out = ((o || '') + '\n' + (er || '')).trim();
        sendJson(res, 200, { ok: !e, lines: [out || (e ? e.message : '完成')] });
      });
    });
    return;
  }

  sendJson(res, 404, { ok: false, error: 'not found' });
});

server.listen(PORT, () => {
  console.log('Harness Kit 控制台已启动: http://127.0.0.1:' + PORT + '/');
  console.log('中枢目录: ' + HARNESS);
  console.log('git: ' + GIT + ' | gh: ' + GH);
});

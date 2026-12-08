'use strict';

const $ = (id) => document.getElementById(id);
const term = $('term');

function line(text, cls = '') {
  const div = document.createElement('div');
  if (cls) div.className = cls;
  div.textContent = text;
  term.appendChild(div);
  term.scrollTop = term.scrollHeight;
}

async function loadState() {
  line('> 加载项目列表…', 'dim');
  try {
    const res = await fetch('/api/state');
    const data = await res.json();
    if (data.hub) $('hubName').textContent = data.hub;
    const box = $('projects');
    if (!data.projects || data.projects.length === 0) {
      box.innerHTML = '<div class="empty">暂无项目，用 new-project.ps1 新建</div>';
      return;
    }
    box.innerHTML = '';
    data.projects.forEach((p) => {
      const row = document.createElement('div');
      row.className = 'project';
      row.innerHTML =
        '<div class="name" title="' + esc(p.name) + '">' + esc(p.name) + '</div>' +
        '<div class="repo" title="' + esc(p.repo) + '">' + esc(p.repo) + '</div>' +
        '<div class="path" title="' + esc(p.path) + '">' + esc(p.path) + '</div>' +
        '<div class="badge">' + esc(p.status || '—') + '</div>';
      box.appendChild(row);
    });
    line('  已加载 ' + data.projects.length + ' 个项目', 'ok');
  } catch (e) {
    line('  加载失败：' + e.message, 'err');
  }
}

function esc(s) {
  return String(s == null ? '' : s).replace(/[&<>"']/g, (c) =>
    ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

$('refreshBtn').onclick = loadState;

$('actionForm').addEventListener('submit', async (e) => {
  e.preventDefault();
  const action = $('action').value;
  const arg = $('arg').value.trim();
  const msg = $('msg').value.trim();
  const btn = $('runBtn');
  btn.disabled = true;
  $('status').textContent = '执行中…';

  line('> ' + action + (arg ? ' ' + arg : '') + (msg ? '  # ' + msg : ''), 'cmd');
  try {
    const res = await fetch('/api/action', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ action, arg, msg })
    });
    const data = await res.json();
    (data.lines || (data.output ? [data.output] : [JSON.stringify(data)]))
      .forEach((l) => line(l, data.ok ? 'ok' : 'err'));
    $('status').textContent = data.ok ? '成功' : '失败';
  } catch (err) {
    line('请求失败：' + err.message, 'err');
    $('status').textContent = '失败';
  } finally {
    btn.disabled = false;
  }
});

loadState();

// Troubleshooting field guide: symptom search + triage wizard.
// Progressive enhancement — the page is fully usable without this file.
(function () {
  'use strict';
  const root = document.getElementById('tsg-finder');
  if (!root) return;
  const q = document.getElementById('tsg-q');
  const out = document.getElementById('tsg-results');
  const wiz = document.getElementById('tsg-wiz');
  const T = root.dataset;

  const norm = s => (s || '').toLowerCase().replace(/[\u2018\u2019\u201c\u201d"]/g, ' ');
  const cards = Array.from(document.querySelectorAll('.sym')).map(el => ({
    id: el.id.replace(/^s-/, ''),
    title: el.querySelector('.sym-title').textContent.trim(),
    layer: el.querySelector('.sym-layer').textContent.trim(),
    head: norm(el.querySelector('.sym-title').textContent + ' ' + el.querySelector('.sym-quote').textContent),
    keys: norm(el.dataset.keys),
    body: norm(el.textContent),
  }));
  const byId = Object.fromEntries(cards.map(c => [c.id, c]));
  const logs = Array.from(document.querySelectorAll('tr[data-log]')).map(tr => ({
    mn: tr.dataset.log.toLowerCase(), card: tr.dataset.card,
  }));

  function search(raw) {
    const query = norm(raw).trim();
    if (query.length < 2) return [];
    const score = Object.create(null);
    // A pasted log line: match any known mnemonic contained in it (or a fragment of one).
    const mn = query.match(/%?[a-z0-9_]+-\d-[a-z0-9_]+/);
    for (const l of logs) {
      const bare = l.mn.replace(/^%/, '');
      // A recognised log message outranks any keyword overlap.
      if (query.includes(bare) || (mn && bare.includes(mn[0].replace(/^%/, '')))) score[l.card] = (score[l.card] || 0) + 1000;
    }
    const toks = query.split(/[\s,;|]+/).filter(t => t.length > 1);
    for (const c of cards) {
      let s = 0;
      if (c.head.includes(query)) s += 6;
      for (const t of toks) {
        if (c.head.includes(t)) s += 3;
        else if (c.keys.includes(t)) s += 2;
        else if (c.body.includes(t)) s += 1;
      }
      if (s) score[c.id] = (score[c.id] || 0) + s;
    }
    return Object.keys(score).sort((a, b) => score[b] - score[a]).slice(0, 6).map(id => byId[id]).filter(Boolean);
  }

  function link(c) {
    const a = document.createElement('a');
    a.href = '#s-' + c.id;
    a.className = 'tsg-hit';
    const t = document.createElement('span'); t.className = 'tsg-hit-title'; t.textContent = c.title;
    const l = document.createElement('span'); l.className = 'tsg-hit-layer'; l.textContent = c.layer;
    a.append(l, t);
    return a;
  }

  function renderResults() {
    out.textContent = '';
    if (!q.value.trim()) return;
    const hits = search(q.value);
    if (!hits.length) {
      const p = document.createElement('p'); p.className = 'tsg-empty'; p.textContent = T.empty;
      out.append(p); return;
    }
    hits.forEach(c => out.append(link(c)));
  }

  q.addEventListener('input', renderResults);
  q.addEventListener('keydown', e => {
    if (e.key === 'Enter') { const first = out.querySelector('a'); if (first) { e.preventDefault(); location.hash = first.hash; } }
    if (e.key === 'Escape') { q.value = ''; renderResults(); }
  });
  document.addEventListener('keydown', e => {
    if (e.key === '/' && document.activeElement !== q && !/input|textarea/i.test(document.activeElement.tagName)) {
      e.preventDefault(); q.focus();
    }
  });

  // Triage wizard
  let tree = null;
  try { tree = JSON.parse(document.getElementById('tsg-tree').textContent); } catch (_) { tree = null; }
  const path = [];

  function button(label, onClick, cls) {
    const b = document.createElement('button');
    b.type = 'button'; b.className = cls || 'tsg-opt'; b.textContent = label;
    b.addEventListener('click', onClick);
    return b;
  }

  function renderWizard() {
    if (!tree) return;
    wiz.textContent = '';
    let node = tree;
    for (const i of path) node = node.a[i][1];
    if (Array.isArray(node)) {
      const p = document.createElement('p'); p.className = 'tsg-q'; p.textContent = T.leaf;
      wiz.append(p);
      const list = document.createElement('div'); list.className = 'tsg-leaf';
      node.forEach(id => byId[id] && list.append(link(byId[id])));
      wiz.append(list);
    } else {
      const p = document.createElement('p'); p.className = 'tsg-q'; p.textContent = node.q;
      wiz.append(p);
      const opts = document.createElement('div'); opts.className = 'tsg-opts';
      node.a.forEach((a, i) => opts.append(button(a[0], () => { path.push(i); renderWizard(); })));
      wiz.append(opts);
    }
    if (path.length) {
      const nav = document.createElement('div'); nav.className = 'tsg-nav';
      nav.append(button(T.back, () => { path.pop(); renderWizard(); }, 'tsg-navbtn'),
                 button(T.restart, () => { path.length = 0; renderWizard(); }, 'tsg-navbtn'));
      wiz.append(nav);
    }
  }

  renderWizard();
  root.hidden = false;
})();

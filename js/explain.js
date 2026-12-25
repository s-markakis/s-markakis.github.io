// Click-to-open explanations for networking terms. Marks the first use of each
// term from explain.json in a post's prose and opens a native popover next to it.
// Loaded by writeup-enhance.js on networking posts only. A post that brings its
// own boxes (button.xp in the HTML, e.g. build-airport) is left alone.
(function () {
  const MAX = 16;        // per post: advanced terms first, basic ones fill up
  const PER_BLOCK = 2;   // per paragraph, list item or cell
  const SKIP = 'a,button,code,pre,kbd,svg,h1,h2,h3,h4,h5,h6,th,label,summary,details,nav,footer,script,style,' +
    '.callout-label,.prereqs-label,.section-num,.post-meta,.post-subtitle,.tags,.term-wrap,.diagram-wrap,.bx,.takeaways,.cta-card,[class^="sp1r4-"],[hidden]';
  if (!('popover' in HTMLElement.prototype) || document.querySelector('.xp')) return;

  const slug = (location.pathname.split('/').pop() || '').replace(/\.html$/i, '');
  const EL = /-el$/.test(slug);
  const STR = EL
    ? { tip: 'Πρόσεξε:', more: 'Περισσότερα →', close: 'Κλείσιμο', hint: ['Κάνε κλικ σε όποια λέξη έχει ', ' για μια σύντομη εξήγηση.'] }
    : { tip: 'Watch out:', more: 'Read more →', close: 'Close', hint: ['Click any word with a ', ' for a short explanation.'] };

  const CSS = `
  .xp{font:inherit;color:inherit;letter-spacing:inherit;background:none;border:0;border-bottom:1.5px dotted var(--accent);border-radius:0;padding:0;margin:0;cursor:pointer;}
  .xp::after,.xp-q::after{content:"?" / "";display:inline-block;width:1.25em;height:1.25em;margin-left:.3em;border-radius:50%;background:var(--accent);color:#fff;font:700 .62em/1.25em var(--font-body);text-align:center;vertical-align:.35em;}
  .xp:hover,.xp:focus-visible,.xp[aria-expanded="true"]{background:var(--code-bg);}
  .xp:focus-visible{outline:2px solid var(--accent);outline-offset:3px;}
  .xp-hint{font-size:.85rem;margin:0 0 2rem;}
  .xp-box{width:min(27rem,calc(100vw - 2rem));max-height:75vh;overflow:auto;background:var(--card);border:1px solid var(--rule);border-top:3px solid var(--accent);border-radius:8px;padding:1rem 1.2rem 1.1rem;box-shadow:0 12px 40px rgba(0,0,0,.28);text-align:left;}
  .xp-box p{margin:0 0 .6rem;font-size:.9rem;line-height:1.6;color:var(--mid);}
  .xp-box p.xp-t{font-family:var(--font-disp);font-weight:700;font-size:1.1rem;letter-spacing:.03em;color:var(--head);margin-right:2rem;}
  .xp-box p.xp-h{margin:0;padding:.55rem .8rem;border-left:3px solid var(--gotcha);background:var(--code-bg);}
  .xp-box p.xp-m{margin:.7rem 0 0;}
  .xp-x{position:absolute;top:.55rem;right:.6rem;width:2rem;height:2rem;border:0;border-radius:50%;background:none;color:var(--body);font-size:1.3rem;line-height:1;cursor:pointer;}
  .xp-x:hover,.xp-x:focus-visible{background:var(--code-bg);color:var(--head);}
  @supports (position-area:bottom){@media (min-width:601px){.xp-box{inset:auto;margin:.5rem 0;position-area:bottom span-right;position-try-fallbacks:flip-inline,flip-block,flip-block flip-inline;}}}
  @media (max-width:600px){.xp-box{inset:auto 0 0 0;margin:0;width:100%;max-width:100%;border-radius:14px 14px 0 0;padding-bottom:calc(1.2rem + env(safe-area-inset-bottom));}.xp-box::backdrop{background:rgba(0,0,0,.35);}}
  @media print{.xp{border:0;}.xp::after,.xp-hint{display:none;}}`;

  function el(tag, cls, text) {
    const n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text) n.textContent = text;
    return n;
  }

  // First visible use of a term. Returns [text node, index, matched text, block].
  function find(root, re, used) {
    const walk = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    for (let n; (n = walk.nextNode());) {
      const m = re.exec(n.data);
      if (!m) continue;
      const block = n.parentElement.closest('p,li,td');
      if (!block || !root.contains(block) || n.parentElement.closest(SKIP)) continue;
      if ((used.get(block) || 0) >= PER_BLOCK || !block.getClientRects().length) continue;
      return [n, m.index, m[0], block];
    }
    return null;
  }

  function box(t, noEl) {
    const [title, what, tip] = t[EL ? 'el' : 'en'];
    const b = el('div', 'xp-box');
    b.id = 'xp-' + t.id;
    b.popover = 'auto';
    b.setAttribute('role', 'dialog');
    b.setAttribute('aria-label', title);
    const x = el('button', 'xp-x', '×');
    x.type = 'button';
    x.setAttribute('aria-label', STR.close);
    x.addEventListener('click', () => b.hidePopover());
    const h = el('p', 'xp-h');
    h.append(el('strong', '', STR.tip), ' ' + tip);
    b.append(el('p', 'xp-t', title), x, el('p', '', what), h);
    const post = t.post + (EL && !noEl.includes(t.post) ? '-el' : '');
    if (post.replace(/-el$/, '') !== slug.replace(/-el$/, '')) {
      const a = el('a', '', STR.more);
      a.href = post + '.html';
      const m = el('p', 'xp-m');
      m.append(a);
      b.append(m);
    }
    return b;
  }

  function run(g) {
    const root = document.querySelector('.wrap');
    const intro = document.querySelector('.thesis-card') || document.querySelector('.title-rule');
    if (!root || !intro) return;
    const used = new Map();
    let n = 0;
    for (const t of [...g.terms.filter(t => !t.basic), ...g.terms.filter(t => t.basic)]) {
      if (n >= MAX) break;
      const hit = find(root, new RegExp('(?<![\\w-])(?:' + t.re + ')(?![\\w-])'), used);
      if (!hit) continue;
      const [node, at, word, block] = hit;
      const b = el('button', 'xp', word);
      b.type = 'button';
      const pop = box(t, g.no_el);
      b.popoverTargetElement = pop;
      const rest = node.splitText(at);
      rest.data = rest.data.slice(word.length);
      rest.before(b);
      root.append(pop);
      used.set(block, (used.get(block) || 0) + 1);
      n++;
    }
    if (!n) return;
    document.head.append(el('style', '', CSS));
    const hint = el('p', 'xp-hint');
    hint.append(STR.hint[0], el('span', 'xp-q'), STR.hint[1]);
    intro.after(hint);
  }

  fetch('../js/explain.json').then(r => (r.ok ? r.json() : null)).then(g => g && run(g)).catch(() => {});
})();

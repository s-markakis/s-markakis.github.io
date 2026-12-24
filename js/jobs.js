// Job albums: each .job shows one cover; clicking it opens that job's photos in a dialog.
// Without JS the cover is a plain link to its photo.
(() => {
  const jobs = document.querySelectorAll('.job');
  if (!jobs.length || !window.HTMLDialogElement) return;

  const el = (tag, cls, text) => {
    const n = document.createElement(tag);
    n.className = cls;
    if (text) n.textContent = text;
    return n;
  };
  const box = el('dialog', 'job-view');
  const strip = el('div', 'job-strip');
  const prev = el('button', 'job-btn job-prev', '‹');
  const next = el('button', 'job-btn job-next', '›');
  const close = el('button', 'job-btn job-close', '×');
  const count = el('div', 'job-count');
  strip.tabIndex = 0;
  box.append(strip, prev, next, close, count);
  document.body.append(box);

  const total = () => strip.children.length;
  const current = () => Math.round(strip.scrollLeft / (strip.clientWidth || 1));
  const go = (step) => strip.scrollTo({ left: (current() + step) * strip.clientWidth });
  const update = () => {
    const i = current();
    count.textContent = `${i + 1} / ${total()}`;
    prev.disabled = i === 0;
    next.disabled = i === total() - 1;
  };

  function open(job) {
    const greek = document.documentElement.lang === 'el';
    box.setAttribute('aria-label', greek ? 'Φωτογραφίες εγκατάστασης' : 'Installation photos');
    prev.setAttribute('aria-label', greek ? 'Προηγούμενη' : 'Previous');
    next.setAttribute('aria-label', greek ? 'Επόμενη' : 'Next');
    close.setAttribute('aria-label', greek ? 'Κλείσιμο' : 'Close');
    strip.replaceChildren(...[...job.querySelectorAll('a')].map((a) => {
      const slide = el('div', 'job-slide');
      const img = el('img', '');
      img.src = a.href;
      img.alt = a.querySelector('img').alt;
      slide.append(img);
      return slide;
    }));
    box.classList.toggle('is-single', total() === 1);
    box.showModal();
    strip.scrollLeft = 0;
    update();
    strip.focus();
  }

  jobs.forEach((job) => job.addEventListener('click', (e) => {
    if (e.metaKey || e.ctrlKey || e.shiftKey) return;
    e.preventDefault();
    open(job);
  }));
  prev.addEventListener('click', () => go(-1));
  next.addEventListener('click', () => go(1));
  close.addEventListener('click', () => box.close());
  strip.addEventListener('scroll', update, { passive: true });
  box.addEventListener('keydown', (e) => {
    const step = { ArrowLeft: -1, ArrowRight: 1 }[e.key];
    if (step) { e.preventDefault(); go(step); }
  });
  box.addEventListener('click', (e) => { if (e.target.tagName !== 'IMG' && !e.target.closest('button')) box.close(); });
})();

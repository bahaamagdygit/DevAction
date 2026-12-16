const R = (a, b) => a + Math.random() * (b - a);
const RI = (a, b) => Math.floor(R(a, b));
const pick = a => a[RI(0, a.length)];
const C = { cyan: '#22d3ee', green: '#34d399', pink: '#f472b6', amber: '#fbbf24', red: '#f87171', violet: '#a78bfa', blue: '#60a5fa', dim: '#5b6a92', line: '#18213a', text: '#c8d3f5' };
function rgba(h, a) { const n = parseInt(h.slice(1), 16); return `rgba(${n >> 16},${(n >> 8) & 255},${n & 255},${a})`; }
function fmt(n) { return Math.round(n).toLocaleString('en-US'); }
function hex(n) { let s = ''; while (s.length < n) s += Math.floor(Math.random() * 16).toString(16); return s; }
function fit(c) {
  const d = window.devicePixelRatio || 1, r = c.getBoundingClientRect();
  const w = Math.max(1, Math.floor(r.width)), h = Math.max(1, Math.floor(r.height));
  if (c.width !== w * d || c.height !== h * d) { c.width = w * d; c.height = h * d; }
  const x = c.getContext('2d'); x.setTransform(d, 0, 0, d, 0, 0); return { x, w, h };
}
function clock(el) { const t = () => el.textContent = new Date().toLocaleTimeString('en-GB'); t(); setInterval(t, 1000); }
function walk(v, step, lo, hi) { return Math.min(hi, Math.max(lo, v + R(-step, step))); }

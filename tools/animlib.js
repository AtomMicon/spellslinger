// Klei anim.bin reader/writer and a small software renderer for checking player poses
// without starting the game.
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const { readKtex, writePng, readBuild } = require('./ktex2png');

function kleiHash(s) {
  let h = 0;
  for (const c of s.toLowerCase()) h = (c.charCodeAt(0) + (h << 6) + (h << 16) - h) >>> 0;
  return h;
}

// ---------- zip reading (stored or deflate) ----------
function readZip(file) {
  const b = fs.readFileSync(file);
  let e = b.length - 22;
  while (e >= 0 && b.readUInt32LE(e) !== 0x06054b50) e--;
  const n = b.readUInt16LE(e + 10);
  let o = b.readUInt32LE(e + 16);
  const files = {};
  for (let i = 0; i < n; i++) {
    const method = b.readUInt16LE(o + 10), csize = b.readUInt32LE(o + 20);
    const nl = b.readUInt16LE(o + 28), xl = b.readUInt16LE(o + 30), cl = b.readUInt16LE(o + 32), lo = b.readUInt32LE(o + 42);
    const name = b.toString('latin1', o + 46, o + 46 + nl);
    const lnl = b.readUInt16LE(lo + 26), lxl = b.readUInt16LE(lo + 28);
    const data = b.subarray(lo + 30 + lnl + lxl, lo + 30 + lnl + lxl + csize);
    files[name] = method === 0 ? Buffer.from(data) : zlib.inflateRawSync(data);
    o += 46 + nl + xl + cl;
  }
  return files;
}

// ---------- anim.bin ----------
function parseAnim(b) {
  let o = 0;
  const u32 = () => { const v = b.readUInt32LE(o); o += 4; return v; };
  const f32 = () => { const v = b.readFloatLE(o); o += 4; return v; };
  const str = () => { const n = u32(); const s = b.toString('latin1', o, o + n); o += n; return s; };
  if (b.toString('latin1', 0, 4) !== 'ANIM') throw new Error('not an anim.bin');
  o = 4;
  const version = u32(); u32(); u32(); u32();
  const na = u32();
  const anims = [];
  for (let a = 0; a < na; a++) {
    const name = str(), facing = b[o++], root = u32(), fps = f32(), nf = u32();
    const frames = [];
    for (let f = 0; f < nf; f++) {
      const bbox = [f32(), f32(), f32(), f32()];
      const ne = u32(); const events = []; for (let i = 0; i < ne; i++) events.push(u32());
      const nel = u32(); const elements = [];
      for (let i = 0; i < nel; i++) {
        elements.push({ sym: u32(), frame: u32(), layer: u32(), m: [f32(), f32(), f32(), f32(), f32(), f32()], z: f32() });
      }
      frames.push({ bbox, events, elements });
    }
    anims.push({ name, facing, root, fps, frames });
  }
  const names = {};
  if (o < b.length) { const nh = u32(); for (let i = 0; i < nh; i++) { const h = u32(); names[h] = str(); } }
  return { version, anims, names };
}

function writeAnim(anim) {
  const out = [];
  const u32 = v => { const b = Buffer.alloc(4); b.writeUInt32LE(v >>> 0); out.push(b); };
  const f32 = v => { const b = Buffer.alloc(4); b.writeFloatLE(v); out.push(b); };
  const str = s => { u32(s.length); out.push(Buffer.from(s, 'latin1')); };
  out.push(Buffer.from('ANIM', 'latin1'));
  let nel = 0, nfr = 0, nev = 0;
  for (const a of anim.anims) for (const f of a.frames) { nfr++; nel += f.elements.length; nev += f.events.length; }
  u32(anim.version); u32(nel); u32(nfr); u32(nev); u32(anim.anims.length);
  for (const a of anim.anims) {
    str(a.name); out.push(Buffer.from([a.facing])); u32(a.root); f32(a.fps); u32(a.frames.length);
    for (const f of a.frames) {
      for (const v of f.bbox) f32(v);
      u32(f.events.length); for (const e of f.events) u32(e);
      u32(f.elements.length);
      for (const e of f.elements) { u32(e.sym); u32(e.frame); u32(e.layer); for (const v of e.m) f32(v); f32(e.z); }
    }
  }
  const hs = Object.keys(anim.names);
  u32(hs.length);
  for (const h of hs) { u32(Number(h)); str(anim.names[h]); }
  return Buffer.concat(out);
}

// ---------- builds from zips ----------
function loadBuildZip(file) {
  const files = readZip(file);
  const tmp = fs.mkdtempSync(path.join(require('os').tmpdir(), 'bld'));
  for (const [n, d] of Object.entries(files)) if (!n.includes('/')) fs.writeFileSync(path.join(tmp, n), d);
  const build = readBuild(path.join(tmp, 'build.bin'));
  build.atlasImgs = build.atlases.map(a => readKtex(path.join(tmp, a)));
  const bySym = {};
  for (const s of build.symbols) bySym[s.hash] = s;
  build.bySym = bySym;
  return build;
}

// ---------- renderer ----------
// Draws one frame. builds: list of builds searched in order; overrides: { symbolHash: [build, symbolHash] }
// hidden: layer names not drawn. Returns { w, h, rgba }.
function renderFrame(frame, names, builds, opts = {}) {
  const W = opts.w || 400, H = opts.h || 450, ox = opts.ox || 200, oy = opts.oy || 380, sc = opts.scale || 1;
  const hidden = new Set((opts.hidden || []).map(s => kleiHash(s)));
  const img = Buffer.alloc(W * H * 4);
  // elements are stored front to back: draw from the last one
  const els = [...frame.elements].reverse();
  for (const e of els) {
    if (hidden.has(e.layer)) continue;
    let build = null, sym = null;
    const ov = opts.overrides && opts.overrides[e.sym];
    if (ov) { build = ov[0]; sym = build.bySym[ov[1]]; }
    else for (const b of builds) { if (b.bySym[e.sym]) { build = b; sym = b.bySym[e.sym]; break; } }
    if (!sym) continue;
    const fr = sym.frames.find(f => e.frame >= f.num && e.frame < f.num + f.dur) || null;
    if (!fr) continue;
    const [a, b2, c, d, tx, ty] = e.m;
    const vs = build.verts.slice(fr.vstart, fr.vstart + fr.vcount);
    for (let t = 0; t + 2 < vs.length; t += 3) {
      const tri = [vs[t], vs[t + 1], vs[t + 2]].map(v => ({
        x: ox + (a * v.x + c * v.y + tx) * sc, y: oy + (b2 * v.x + d * v.y + ty) * sc, u: v.u, v: v.v, w: v.w,
      }));
      const atlas = build.atlasImgs[Math.round(tri[0].w) || 0] || build.atlasImgs[0];
      rasterTri(img, W, H, tri, atlas);
    }
  }
  return { w: W, h: H, rgba: img };
}

function rasterTri(img, W, H, [p0, p1, p2], atlas) {
  const minx = Math.max(0, Math.floor(Math.min(p0.x, p1.x, p2.x))), maxx = Math.min(W - 1, Math.ceil(Math.max(p0.x, p1.x, p2.x)));
  const miny = Math.max(0, Math.floor(Math.min(p0.y, p1.y, p2.y))), maxy = Math.min(H - 1, Math.ceil(Math.max(p0.y, p1.y, p2.y)));
  const den = (p1.y - p2.y) * (p0.x - p2.x) + (p2.x - p1.x) * (p0.y - p2.y);
  if (Math.abs(den) < 1e-9) return;
  for (let y = miny; y <= maxy; y++) for (let x = minx; x <= maxx; x++) {
    const px = x + 0.5, py = y + 0.5;
    const l0 = ((p1.y - p2.y) * (px - p2.x) + (p2.x - p1.x) * (py - p2.y)) / den;
    const l1 = ((p2.y - p0.y) * (px - p2.x) + (p0.x - p2.x) * (py - p2.y)) / den;
    const l2 = 1 - l0 - l1;
    if (l0 < -1e-6 || l1 < -1e-6 || l2 < -1e-6) continue;
    const u = l0 * p0.u + l1 * p1.u + l2 * p2.u, v = l0 * p0.v + l1 * p1.v + l2 * p2.v;
    const sx = Math.min(atlas.w - 1, Math.max(0, Math.floor(u * atlas.w)));
    const sy = Math.min(atlas.h - 1, Math.max(0, Math.floor((1 - v) * atlas.h)));
    const s = (sy * atlas.w + sx) * 4, dpos = (y * W + x) * 4;
    const sa = atlas.rgba[s + 3] / 255;
    if (sa === 0) continue;
    // atlas colours are premultiplied
    for (let k = 0; k < 3; k++) img[dpos + k] = Math.min(255, atlas.rgba[s + k] + img[dpos + k] * (1 - sa));
    img[dpos + 3] = Math.min(255, atlas.rgba[s + 3] + img[dpos + 3] * (1 - sa));
  }
}

// Un-premultiplies and puts the picture on a flat background so it is easy to look at
function flatten(r, bg = [90, 75, 60]) {
  const out = Buffer.alloc(r.rgba.length);
  for (let i = 0; i < r.rgba.length; i += 4) {
    const a = r.rgba[i + 3] / 255;
    for (let k = 0; k < 3; k++) out[i + k] = Math.min(255, r.rgba[i + k] + bg[k] * (1 - a));
    out[i + 3] = 255;
  }
  return { w: r.w, h: r.h, rgba: out };
}

// Places several renders side by side
function sheet(list, cols) {
  const w = list[0].w, h = list[0].h, rows = Math.ceil(list.length / cols);
  const out = Buffer.alloc(w * cols * h * rows * 4);
  list.forEach((r, i) => {
    const cx = (i % cols) * w, cy = Math.floor(i / cols) * h;
    for (let y = 0; y < h; y++) r.rgba.copy(out, ((cy + y) * w * cols + cx) * 4, y * w * 4, (y + 1) * w * 4);
  });
  return { w: w * cols, h: h * rows, rgba: out };
}

module.exports = { kleiHash, readZip, parseAnim, writeAnim, loadBuildZip, renderFrame, flatten, sheet, writePng };

// Packs one PNG into a DST anim zip (build.bin + atlas-0.tex) that the game can load
// as a swap build, e.g. for owner.AnimState:OverrideSymbol("swap_object", build, symbol).
// Works without the Don't Starve Mod Tools.
//
//   node png2build.js <image.png> <pivot> <build_name> <out.zip> [symbol_name]
//
// <pivot> is either "x,y" in image pixels or a copy of the image with a pure red
// cross drawn on the pivot (the cross centre is found by comparing the two images).
// symbol_name defaults to build_name.
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

// ---------- PNG ----------
function readPng(file) {
  const b = fs.readFileSync(file);
  let o = 8, w, h, ct, bd;
  const idat = [];
  while (o < b.length) {
    const len = b.readUInt32BE(o), t = b.toString('latin1', o + 4, o + 8), d = b.subarray(o + 8, o + 8 + len);
    if (t === 'IHDR') { w = d.readUInt32BE(0); h = d.readUInt32BE(4); bd = d[8]; ct = d[9]; if (d[12]) throw new Error('interlaced PNG is not supported'); }
    if (t === 'IDAT') idat.push(d);
    o += 12 + len;
  }
  if (bd !== 8) throw new Error('only 8-bit PNG is supported');
  const bpp = { 6: 4, 2: 3, 0: 1, 4: 2 }[ct];
  if (!bpp) throw new Error('unsupported PNG colour type ' + ct + ' (save as RGBA)');
  const raw = zlib.inflateSync(Buffer.concat(idat));
  const out = Buffer.alloc(w * h * 4), stride = w * bpp;
  let prev = Buffer.alloc(stride);
  for (let y = 0; y < h; y++) {
    const f = raw[y * (stride + 1)];
    const line = Buffer.from(raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1)));
    for (let i = 0; i < stride; i++) {
      const a = i >= bpp ? line[i - bpp] : 0, up = prev[i], c = i >= bpp ? prev[i - bpp] : 0;
      let v = line[i];
      if (f === 1) v += a;
      else if (f === 2) v += up;
      else if (f === 3) v += (a + up) >> 1;
      else if (f === 4) { const p = a + up - c, pa = Math.abs(p - a), pb = Math.abs(p - up), pc = Math.abs(p - c); v += pa <= pb && pa <= pc ? a : pb <= pc ? up : c; }
      line[i] = v & 255;
    }
    for (let x = 0; x < w; x++) {
      const s = x * bpp, d = (y * w + x) * 4;
      if (bpp >= 3) { out[d] = line[s]; out[d + 1] = line[s + 1]; out[d + 2] = line[s + 2]; out[d + 3] = bpp === 4 ? line[s + 3] : 255; }
      else { out[d] = out[d + 1] = out[d + 2] = line[s]; out[d + 3] = bpp === 2 ? line[s + 1] : 255; }
    }
    prev = line;
  }
  return { w, h, rgba: out };
}

function findPivot(img, arg) {
  const m = /^(-?[\d.]+),(-?[\d.]+)$/.exec(arg);
  if (m) return [parseFloat(m[1]), parseFloat(m[2])];
  const p = readPng(arg);
  if (p.w !== img.w || p.h !== img.h) throw new Error('pivot image size differs from the image');
  // centre of the cross = the column and row holding the most changed pixels
  const col = new Array(img.w).fill(0), row = new Array(img.h).fill(0);
  let n = 0;
  for (let i = 0; i < img.w * img.h; i++) {
    if (img.rgba.compare(p.rgba, i * 4, i * 4 + 4, i * 4, i * 4 + 4) !== 0) { col[i % img.w]++; row[Math.floor(i / img.w)]++; n++; }
  }
  if (n === 0) throw new Error('pivot image is identical to the image: draw a red cross on it');
  const best = a => a.indexOf(Math.max(...a));
  return [best(col) + 0.5, best(row) + 0.5];
}

// ---------- KTEX (uncompressed RGBA with mipmaps) ----------
function makeKtex(w, h, rgba) {
  // Klei textures use premultiplied alpha
  let level = Buffer.from(rgba);
  for (let i = 0; i < level.length; i += 4) {
    const a = level[i + 3];
    for (let k = 0; k < 3; k++) level[i + k] = Math.round(level[i + k] * a / 255);
  }
  const mips = [];
  let lw = w, lh = h;
  for (;;) {
    // stored bottom-up
    const flipped = Buffer.alloc(level.length);
    for (let y = 0; y < lh; y++) level.copy(flipped, (lh - 1 - y) * lw * 4, y * lw * 4, (y + 1) * lw * 4);
    mips.push({ w: lw, h: lh, data: flipped });
    if (lw === 1 && lh === 1) break;
    const nw = Math.max(1, lw >> 1), nh = Math.max(1, lh >> 1);
    const next = Buffer.alloc(nw * nh * 4);
    for (let y = 0; y < nh; y++) for (let x = 0; x < nw; x++) for (let k = 0; k < 4; k++) {
      let s = 0;
      for (const [dx, dy] of [[0, 0], [1, 0], [0, 1], [1, 1]]) {
        const sx = Math.min(lw - 1, x * 2 + dx), sy = Math.min(lh - 1, y * 2 + dy);
        s += level[(sy * lw + sx) * 4 + k];
      }
      next[(y * nw + x) * 4 + k] = (s + 2) >> 2;
    }
    level = next; lw = nw; lh = nh;
  }
  // header: platform 0 | pixel format 4 (RGBA) << 4 | texture type 1 (2D) << 9 | mips << 13 | flags 3 << 18 | fill
  const header = (0 | (4 << 4) | (1 << 9) | (mips.length << 13) | (3 << 18) | (0xfff << 20)) >>> 0;
  const parts = [Buffer.from('KTEX', 'latin1')];
  const hb = Buffer.alloc(4); hb.writeUInt32LE(header); parts.push(hb);
  for (const m of mips) {
    const d = Buffer.alloc(10);
    d.writeUInt16LE(m.w, 0); d.writeUInt16LE(m.h, 2); d.writeUInt16LE(m.w * 4, 4); d.writeUInt32LE(m.data.length, 6);
    parts.push(d);
  }
  for (const m of mips) parts.push(m.data);
  return Buffer.concat(parts);
}

// ---------- build.bin ----------
function kleiHash(s) {
  let h = 0;
  for (const c of s.toLowerCase()) h = (c.charCodeAt(0) + (h << 6) + (h << 16) - h) >>> 0;
  return h;
}

// frames: [{ symbol, frame, dur, img, pivot, ax, ay }] where ax, ay is the image's place in the atlas
function makeBuild(buildName, frames, aw, ah) {
  const out = [];
  const u32 = v => { const b = Buffer.alloc(4); b.writeUInt32LE(v >>> 0); out.push(b); };
  const f32 = v => { const b = Buffer.alloc(4); b.writeFloatLE(v); out.push(b); };
  const str = s => { u32(s.length); out.push(Buffer.from(s, 'latin1')); };
  // The game looks symbols up by hash and expects them sorted ascending (all vanilla builds are);
  // unsorted symbols are simply not found and the item turns invisible.
  const symbols = [...new Set(frames.map(f => f.symbol))].sort((a, b) => kleiHash(a) - kleiHash(b));
  out.push(Buffer.from('BILD', 'latin1'));
  u32(6); u32(symbols.length); u32(frames.length); // version, symbols, frames
  str(buildName);
  u32(1); str('atlas-0.tex');
  const verts = [];
  for (const sym of symbols) {
    const list = frames.filter(f => f.symbol === sym).sort((a, b) => a.frame - b.frame);
    u32(kleiHash(sym)); u32(list.length);
    for (const f of list) {
      // build space: x right, y down, origin at the pivot; v = 1 is the top row of the atlas
      // scale only stretches the quad: the atlas keeps the full-resolution pixels
      const k = f.scale || 1, w = f.img.w * k, h = f.img.h * k;
      const x0 = -f.pivot[0] * k, y0 = -f.pivot[1] * k, x1 = x0 + w, y1 = y0 + h;
      const u0 = f.ax / aw, u1 = (f.ax + f.img.w) / aw, vTop = 1 - f.ay / ah, vBot = 1 - (f.ay + f.img.h) / ah;
      u32(f.frame); u32(f.dur); f32((x0 + x1) / 2); f32((y0 + y1) / 2); f32(w); f32(h); u32(verts.length); u32(6);
      verts.push([x0, y0, u0, vTop], [x1, y0, u1, vTop], [x0, y1, u0, vBot], [x1, y0, u1, vTop], [x1, y1, u1, vBot], [x0, y1, u0, vBot]);
    }
  }
  u32(verts.length);
  for (const [x, y, u, v] of verts) { f32(x); f32(y); f32(0); f32(u); f32(v); f32(0); }
  u32(symbols.length);
  for (const sym of symbols) { u32(kleiHash(sym)); str(sym); }
  return Buffer.concat(out);
}

// Rotates an image clockwise (on screen) by deg around its pivot; returns the new image and pivot
function rotate(img, pivot, deg) {
  if (!deg) return { img, pivot };
  const r = deg * Math.PI / 180, c = Math.cos(r), s = Math.sin(r);
  const pts = [[0, 0], [img.w, 0], [0, img.h], [img.w, img.h]].map(([x, y]) => {
    const dx = x - pivot[0], dy = y - pivot[1];
    return [dx * c - dy * s, dx * s + dy * c];
  });
  const minx = Math.floor(Math.min(...pts.map(p => p[0]))) - 1, miny = Math.floor(Math.min(...pts.map(p => p[1]))) - 1;
  const W = Math.ceil(Math.max(...pts.map(p => p[0]))) + 1 - minx, H = Math.ceil(Math.max(...pts.map(p => p[1]))) + 1 - miny;
  const out = Buffer.alloc(W * H * 4);
  const px = (x, y, k) => (x < 0 || y < 0 || x >= img.w || y >= img.h) ? 0 : img.rgba[(y * img.w + x) * 4 + k];
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    // inverse rotation, bilinear sampling weighted by alpha so edges don't go dark
    const dx = x + 0.5 + minx, dy = y + 0.5 + miny;
    const sx = dx * c + dy * s + pivot[0] - 0.5, sy = -dx * s + dy * c + pivot[1] - 0.5;
    const ix = Math.floor(sx), iy = Math.floor(sy), fx = sx - ix, fy = sy - iy;
    const acc = [0, 0, 0, 0];
    for (const [ox, oy, wgt] of [[0, 0, (1 - fx) * (1 - fy)], [1, 0, fx * (1 - fy)], [0, 1, (1 - fx) * fy], [1, 1, fx * fy]]) {
      const a = px(ix + ox, iy + oy, 3) * wgt;
      acc[3] += a;
      for (let k = 0; k < 3; k++) acc[k] += px(ix + ox, iy + oy, k) * a;
    }
    const o = (y * W + x) * 4;
    if (acc[3] > 0) for (let k = 0; k < 3; k++) out[o + k] = Math.round(acc[k] / acc[3]);
    out[o + 3] = Math.round(acc[3]);
  }
  return { img: { w: W, h: H, rgba: out }, pivot: [-minx, -miny] };
}

// Cuts away fully transparent borders, keeping the pivot in place
function trim(img, pivot) {
  let x0 = img.w, y0 = img.h, x1 = -1, y1 = -1;
  for (let y = 0; y < img.h; y++) for (let x = 0; x < img.w; x++) {
    if (img.rgba[(y * img.w + x) * 4 + 3] > 0) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
  }
  if (x1 < 0) return { img, pivot };
  const W = x1 - x0 + 1, H = y1 - y0 + 1, out = Buffer.alloc(W * H * 4);
  for (let y = 0; y < H; y++) img.rgba.copy(out, y * W * 4, ((y0 + y) * img.w + x0) * 4, ((y0 + y) * img.w + x1 + 1) * 4);
  return { img: { w: W, h: H, rgba: out }, pivot: [pivot[0] - x0, pivot[1] - y0] };
}

// Shelf-packs images into one power-of-two atlas, 1 px gap around each
function pack(frames) {
  for (const f of frames) Object.assign(f, trim(f.img, f.pivot));
  const pot = n => { let p = 1; while (p < n) p <<= 1; return p; };
  const order = [...frames].sort((a, b) => b.img.h - a.img.h);
  const total = frames.reduce((s, f) => s + (f.img.w + 2) * (f.img.h + 2), 0);
  let aw = pot(Math.max(Math.sqrt(total), ...frames.map(f => f.img.w + 2)));
  for (;;) {
    let x = 0, y = 0, rowh = 0;
    for (const f of order) {
      if (x + f.img.w + 2 > aw) { x = 0; y += rowh; rowh = 0; }
      f.ax = x + 1; f.ay = y + 1; x += f.img.w + 2; rowh = Math.max(rowh, f.img.h + 2);
    }
    const ah = pot(y + rowh);
    if (ah <= aw * 2) {
      const atlas = Buffer.alloc(aw * ah * 4);
      for (const f of frames) for (let r = 0; r < f.img.h; r++) f.img.rgba.copy(atlas, ((f.ay + r) * aw + f.ax) * 4, r * f.img.w * 4, (r + 1) * f.img.w * 4);
      return { aw, ah, atlas };
    }
    aw *= 2;
  }
}

// ---------- zip ----------
const CRC = (() => { const t = []; for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
function crc32(buf) { let c = 0xffffffff; for (const v of buf) c = CRC[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }
function makeZip(files) {
  const locals = [], centrals = [];
  let offset = 0;
  for (const [name, data] of files) {
    const comp = zlib.deflateRawSync(data, { level: 9 }), crc = crc32(data), nb = Buffer.from(name, 'latin1');
    const lh = Buffer.alloc(30);
    lh.writeUInt32LE(0x04034b50, 0); lh.writeUInt16LE(20, 4); lh.writeUInt16LE(0, 6); lh.writeUInt16LE(8, 8);
    lh.writeUInt16LE(0, 10); lh.writeUInt16LE(0x21, 12); lh.writeUInt32LE(crc, 14);
    lh.writeUInt32LE(comp.length, 18); lh.writeUInt32LE(data.length, 22); lh.writeUInt16LE(nb.length, 26); lh.writeUInt16LE(0, 28);
    locals.push(lh, nb, comp);
    const ch = Buffer.alloc(46);
    ch.writeUInt32LE(0x02014b50, 0); ch.writeUInt16LE(20, 4); ch.writeUInt16LE(20, 6); ch.writeUInt16LE(0, 8); ch.writeUInt16LE(8, 10);
    ch.writeUInt16LE(0, 12); ch.writeUInt16LE(0x21, 14); ch.writeUInt32LE(crc, 16); ch.writeUInt32LE(comp.length, 20);
    ch.writeUInt32LE(data.length, 24); ch.writeUInt16LE(nb.length, 28); ch.writeUInt32LE(offset, 42);
    centrals.push(ch, nb);
    offset += 30 + nb.length + comp.length;
  }
  const cd = Buffer.concat(centrals);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0); end.writeUInt16LE(files.length, 8); end.writeUInt16LE(files.length, 10);
  end.writeUInt32LE(cd.length, 12); end.writeUInt32LE(offset, 16);
  return Buffer.concat([...locals, cd, end]);
}

// ---------- main ----------
module.exports = { readPng, findPivot, kleiHash };
const [imgFile, pivotArg, buildName, outZip, symbolArg] = require.main === module ? process.argv.slice(2) : [];
if (require.main !== module) {
  // used as a library
} else if (imgFile === '--spec') {
  buildFromSpec(pivotArg);
} else {
  if (!outZip) { console.log('usage: node png2build.js <image.png> <x,y | pivot.png> <build_name> <out.zip> [symbol_name]\n       node png2build.js --spec <spec.json>'); process.exit(1); }
  const img = readPng(imgFile);
  // Player animations pick swap_object frames 0..8 by facing and pose. One image has to
  // cover all of them (vanilla staffs use frame 0 lasting 8), otherwise the item vanishes.
  const frames = [{ symbol: symbolArg || buildName, frame: 0, dur: 9, img, pivot: findPivot(img, pivotArg) }];
  const { aw, ah, atlas } = pack(frames);
  fs.mkdirSync(path.dirname(path.resolve(outZip)), { recursive: true });
  fs.writeFileSync(outZip, makeZip([['build.bin', makeBuild(buildName, frames, aw, ah)], ['atlas-0.tex', makeKtex(aw, ah, atlas)]]));
  console.log(`${outZip}: build "${buildName}", ${img.w}x${img.h}, pivot ${frames[0].pivot.join(',')}, atlas ${aw}x${ah}`);
}

// Spec file (JSON), paths relative to the spec file:
// { "build": "swap_x", "out": "../anim/swap_x.zip",
//   "symbols": { "swap_x": [ { "frame": 0, "dur": 9, "image": "x.png", "pivot": "x_pivot.png", "rotate": 0 } ] } }
// "pivot" is "x,y" or a pivot PNG; "rotate" turns the image clockwise around the pivot (degrees);
// "scale" (default 1) draws the image bigger or smaller in game around the pivot;
// "overlays": [png, ...] are laid over the image first (same size, e.g. glowing eyes).
// Icons: { "image", "out", "size": 64, "fit": true } — fit crops empty margins so the icon is bigger.
function buildFromSpec(specFile) {
  const dir = path.dirname(path.resolve(specFile));
  const spec = JSON.parse(fs.readFileSync(specFile, 'utf8'));
  const cache = {};
  const load = f => cache[f] || (cache[f] = readPng(path.resolve(dir, f)));
  const frames = [];
  for (const [symbol, list] of Object.entries(spec.symbols)) {
    for (const e of list) {
      let img = load(e.image);
      if (e.overlays) img = overlay(img, e.overlays.map(load));
      const pivotArg = /^-?[\d.]+,-?[\d.]+$/.test(e.pivot) ? e.pivot : path.resolve(dir, e.pivot);
      const r = rotate(img, findPivot(img, pivotArg), e.rotate || 0);
      frames.push({ symbol, frame: e.frame || 0, dur: e.dur || 1, img: r.img, pivot: r.pivot, rotate: e.rotate || 0, scale: e.scale || 1 });
    }
  }
  if (frames.length === 0) { // icons only (e.g. modicon)
    for (const icon of spec.icons || []) makeIcon(path.resolve(dir, icon.image), path.resolve(dir, icon.out), icon.size || 64, icon.fit);
    return;
  }
  const { aw, ah, atlas } = pack(frames);
  const out = path.resolve(dir, spec.out);
  fs.mkdirSync(path.dirname(out), { recursive: true });
  const files = [['build.bin', makeBuild(spec.build, frames, aw, ah)], ['atlas-0.tex', makeKtex(aw, ah, atlas)]];
  if (spec.anims) files.unshift(['anim.bin', makeItemAnims(spec.bank, spec.anims, frames)]);
  fs.writeFileSync(out, makeZip(files));
  console.log(`${out}: build "${spec.build}", atlas ${aw}x${ah}` + (spec.anims ? `, bank "${spec.bank}" anims ${spec.anims.map(a => a.name).join(' ')}` : ''));
  for (const f of frames) console.log(`  ${f.symbol} frame ${f.frame}+${f.dur}: ${f.img.w}x${f.img.h}, rotate ${f.rotate}, scale ${f.scale}, pivot ${f.pivot.map(v => v.toFixed(1)).join(',')}`);
  for (const icon of spec.icons || []) makeIcon(path.resolve(dir, icon.image), path.resolve(dir, icon.out), icon.size || 64, icon.fit);
}

// Item anims: each one a single still frame showing one frame (default 0) of one symbol, the way
// vanilla ground items are set up ("idle" etc., all facings, 30 fps).
// anims: [{ name, symbol, frame?, offset? }] — offset [x, y] in pixels (y up), e.g. to lift a projectile
function makeItemAnims(bank, anims, frames) {
  const { writeAnim } = require('./animlib');
  const names = {};
  const out = anims.map(a => {
    const num = a.frame || 0;
    const f = frames.find(fr => fr.symbol === a.symbol && num >= fr.frame && num < fr.frame + fr.dur);
    if (!f) throw new Error('anim "' + a.name + '": no frame ' + num + ' of symbol ' + a.symbol);
    names[kleiHash(a.symbol)] = a.symbol;
    const [ox, oy] = a.offset || [0, 0];
    const k = f.scale || 1;
    const cx = (f.img.w / 2 - f.pivot[0]) * k + ox, cy = (f.img.h / 2 - f.pivot[1]) * k - oy;
    return {
      name: a.name, facing: 255, root: kleiHash(bank), fps: 30,
      frames: [{
        bbox: [cx, cy, f.img.w * k, f.img.h * k], events: [],
        elements: [{ sym: kleiHash(a.symbol), frame: num, layer: kleiHash(a.symbol), m: [1, 0, 0, 1, ox, -oy], z: 0 }],
      }],
    };
  });
  return writeAnim({ version: 4, anims: out, names });
}

// Inventory icon: area-averaged down to size x size, written as <out>.tex + <out>.xml
// Lays same-size images over the base (normal alpha blending), e.g. glowing parts.
function overlay(base, layers) {
  const out = Buffer.from(base.rgba);
  for (const l of layers) {
    if (l.w !== base.w || l.h !== base.h) throw new Error('overlay size differs from the image');
    for (let i = 0; i < out.length; i += 4) {
      const a = l.rgba[i + 3] / 255, b = out[i + 3] / 255, o = a + b * (1 - a);
      if (o <= 0) continue;
      for (let k = 0; k < 3; k++) out[i + k] = Math.round((l.rgba[i + k] * a + out[i + k] * b * (1 - a)) / o);
      out[i + 3] = Math.round(o * 255);
    }
  }
  return { w: base.w, h: base.h, rgba: out };
}

// Crops to the drawing and centres it in a square with a small margin, so the icon fills its slot.
function fitSquare(img, pad) {
  let x0 = img.w, y0 = img.h, x1 = -1, y1 = -1;
  for (let y = 0; y < img.h; y++) for (let x = 0; x < img.w; x++) {
    if (img.rgba[(y * img.w + x) * 4 + 3] > 8) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
  }
  if (x1 < 0) return img;
  const side = Math.ceil(Math.max(x1 - x0 + 1, y1 - y0 + 1) * (1 + 2 * pad));
  const ox = Math.round((x0 + x1 + 1) / 2 - side / 2), oy = Math.round((y0 + y1 + 1) / 2 - side / 2);
  const out = Buffer.alloc(side * side * 4);
  for (let y = 0; y < side; y++) for (let x = 0; x < side; x++) {
    const sx = x + ox, sy = y + oy;
    if (sx >= 0 && sy >= 0 && sx < img.w && sy < img.h) img.rgba.copy(out, (y * side + x) * 4, (sy * img.w + sx) * 4, (sy * img.w + sx) * 4 + 4);
  }
  return { w: side, h: side, rgba: out };
}

// "fit": true in the spec crops empty margins first (see fitSquare).
function makeIcon(pngFile, outBase, size, fit) {
  const img = fit ? fitSquare(readPng(pngFile), 0.03) : readPng(pngFile);
  const out = Buffer.alloc(size * size * 4);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const x0 = x * img.w / size, x1 = (x + 1) * img.w / size, y0 = y * img.h / size, y1 = (y + 1) * img.h / size;
    const acc = [0, 0, 0, 0];
    let area = 0;
    for (let sy = Math.floor(y0); sy < Math.ceil(y1); sy++) for (let sx = Math.floor(x0); sx < Math.ceil(x1); sx++) {
      const wgt = (Math.min(x1, sx + 1) - Math.max(x0, sx)) * (Math.min(y1, sy + 1) - Math.max(y0, sy));
      const o = (sy * img.w + sx) * 4, a = img.rgba[o + 3] * wgt;
      for (let k = 0; k < 3; k++) acc[k] += img.rgba[o + k] * a;
      acc[3] += a; area += wgt;
    }
    const o = (y * size + x) * 4;
    if (acc[3] > 0) for (let k = 0; k < 3; k++) out[o + k] = Math.round(acc[k] / acc[3]);
    out[o + 3] = Math.round(acc[3] / area);
  }
  const name = path.basename(outBase);
  fs.mkdirSync(path.dirname(outBase), { recursive: true });
  fs.writeFileSync(outBase + '.tex', makeKtex(size, size, out));
  fs.writeFileSync(outBase + '.xml',
    `<Atlas><Texture filename="${name}.tex" /><Elements><Element name="${name}.tex" u1="0" u2="1" v1="0" v2="1" /></Elements></Atlas>\n`);
  console.log(`${outBase}.tex/.xml: icon ${size}x${size}`);
}

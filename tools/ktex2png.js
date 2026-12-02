// Converts Klei game textures to PNG so vanilla art can serve as drawing templates.
//
//   node ktex2png.js atlas.tex out.png
//       whole texture to PNG
//   node ktex2png.js --build <folder with build.bin + atlas-0.tex> <outdir>
//       cuts every symbol frame out of the atlas; a red cross marks the pivot
//       (the point the game attaches to the hand / the ground)
//
// Only reads files; it never writes into the game folder.
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

// ---------- KTEX ----------
function readKtex(file) {
  const b = fs.readFileSync(file);
  if (b.toString('latin1', 0, 4) !== 'KTEX') throw new Error('not a KTEX file: ' + file);
  const h = b.readUInt32LE(4);
  // newer header layout: platform 4, pixel format 5, texture type 4, mip count 5, flags 2
  const pixfmt = (h >> 4) & 0x1f;
  const mips = (h >> 13) & 0x1f;
  let off = 8;
  const w = b.readUInt16LE(off), hgt = b.readUInt16LE(off + 2);
  off += mips * 10; // skip all mip descriptors, data of mip 0 comes first
  const data = b.subarray(off);
  let rgba;
  if (pixfmt === 0) rgba = decodeDXT(data, w, hgt, 1);
  else if (pixfmt === 1) rgba = decodeDXT(data, w, hgt, 3);
  else if (pixfmt === 2) rgba = decodeDXT(data, w, hgt, 5);
  else if (pixfmt === 4) rgba = Buffer.from(data.subarray(0, w * hgt * 4));
  else throw new Error('unsupported pixel format ' + pixfmt);
  // Klei textures are stored bottom-up
  const flipped = Buffer.alloc(rgba.length);
  for (let y = 0; y < hgt; y++) rgba.copy(flipped, (hgt - 1 - y) * w * 4, y * w * 4, (y + 1) * w * 4);
  return { w, h: hgt, rgba: flipped };
}

function c565(c) {
  return [((c >> 11) & 31) * 255 / 31 | 0, ((c >> 5) & 63) * 255 / 63 | 0, (c & 31) * 255 / 31 | 0];
}

function decodeDXT(d, w, h, kind) {
  const out = Buffer.alloc(w * h * 4);
  const bw = Math.max(1, (w + 3) >> 2), bh = Math.max(1, (h + 3) >> 2);
  const bsize = kind === 1 ? 8 : 16;
  let p = 0;
  for (let by = 0; by < bh; by++) for (let bx = 0; bx < bw; bx++) {
    const alpha = new Array(16).fill(255);
    let cp = p;
    if (kind === 3) {
      for (let i = 0; i < 8; i++) {
        const v = d[p + i];
        alpha[i * 2] = (v & 15) * 17; alpha[i * 2 + 1] = (v >> 4) * 17;
      }
      cp = p + 8;
    } else if (kind === 5) {
      const a0 = d[p], a1 = d[p + 1];
      const tbl = [a0, a1];
      if (a0 > a1) for (let i = 1; i < 7; i++) tbl.push(((7 - i) * a0 + i * a1) / 7 | 0);
      else { for (let i = 1; i < 5; i++) tbl.push(((5 - i) * a0 + i * a1) / 5 | 0); tbl.push(0, 255); }
      let bits = 0n;
      for (let i = 0; i < 6; i++) bits |= BigInt(d[p + 2 + i]) << BigInt(8 * i);
      for (let i = 0; i < 16; i++) alpha[i] = tbl[Number((bits >> BigInt(3 * i)) & 7n)];
      cp = p + 8;
    }
    const c0 = d.readUInt16LE(cp), c1 = d.readUInt16LE(cp + 2);
    const a = c565(c0), b = c565(c1);
    const cols = [a, b];
    if (c0 > c1 || kind !== 1) {
      cols.push(a.map((v, i) => (2 * v + b[i]) / 3 | 0), a.map((v, i) => (v + 2 * b[i]) / 3 | 0));
    } else {
      cols.push(a.map((v, i) => (v + b[i]) / 2 | 0), [0, 0, 0]);
    }
    const idx = d.readUInt32LE(cp + 4);
    for (let i = 0; i < 16; i++) {
      const x = bx * 4 + (i & 3), y = by * 4 + (i >> 2);
      if (x >= w || y >= h) continue;
      const ci = (idx >> (2 * i)) & 3;
      const o = (y * w + x) * 4;
      const col = cols[ci];
      out[o] = col[0]; out[o + 1] = col[1]; out[o + 2] = col[2];
      out[o + 3] = (kind === 1 && c0 <= c1 && ci === 3) ? 0 : alpha[i];
    }
    p += bsize;
  }
  return out;
}

// ---------- PNG ----------
const CRC = (() => { const t = []; for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
function crc32(buf) { let c = 0xffffffff; for (const v of buf) c = CRC[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }
function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type, 'latin1'), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td));
  return Buffer.concat([len, td, crc]);
}
function writePng(file, w, h, rgba) {
  const raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) { raw[y * (w * 4 + 1)] = 0; rgba.copy(raw, y * (w * 4 + 1) + 1, y * w * 4, (y + 1) * w * 4); }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 6;
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]));
}

// ---------- build.bin ----------
function readBuild(file) {
  const b = fs.readFileSync(file);
  let o = 0;
  const u32 = () => { const v = b.readUInt32LE(o); o += 4; return v; };
  const f32 = () => { const v = b.readFloatLE(o); o += 4; return v; };
  const str = () => { const n = u32(); const s = b.toString('latin1', o, o + n); o += n; return s; };
  if (b.toString('latin1', 0, 4) !== 'BILD') throw new Error('not a build.bin');
  o = 4;
  const version = u32(), nsym = u32(); u32();
  const name = str();
  const natl = u32(); const atlases = []; for (let i = 0; i < natl; i++) atlases.push(str());
  const symbols = [];
  for (let s = 0; s < nsym; s++) {
    const hash = u32(), nf = u32(); const frames = [];
    for (let f = 0; f < nf; f++) frames.push({ num: u32(), dur: u32(), x: f32(), y: f32(), w: f32(), h: f32(), vstart: u32(), vcount: u32() });
    symbols.push({ hash, frames });
  }
  const nv = u32(); const verts = [];
  for (let i = 0; i < nv; i++) verts.push({ x: f32(), y: f32(), z: f32(), u: f32(), v: f32(), w: f32() });
  const names = {};
  if (o < b.length) { const nh = u32(); for (let i = 0; i < nh; i++) { const hsh = u32(); names[hsh] = str(); } }
  return { version, name, atlases, symbols, verts, names };
}

function cutBuild(dir, outdir) {
  const build = readBuild(path.join(dir, 'build.bin'));
  const atlas = readKtex(path.join(dir, build.atlases[0] || 'atlas-0.tex'));
  fs.mkdirSync(outdir, { recursive: true });
  for (const sym of build.symbols) {
    const sname = build.names[sym.hash] || String(sym.hash);
    for (const fr of sym.frames) {
      if (fr.vcount === 0) continue;
      const vs = build.verts.slice(fr.vstart, fr.vstart + fr.vcount);
      const minx = Math.min(...vs.map(v => v.x)), maxx = Math.max(...vs.map(v => v.x));
      const miny = Math.min(...vs.map(v => v.y)), maxy = Math.max(...vs.map(v => v.y));
      const minu = Math.min(...vs.map(v => v.u)), maxu = Math.max(...vs.map(v => v.u));
      const minv = Math.min(...vs.map(v => v.v)), maxv = Math.max(...vs.map(v => v.v));
      const W = Math.max(1, Math.round(maxx - minx)), H = Math.max(1, Math.round(maxy - miny));
      const ax = minu * atlas.w, ay = (1 - maxv) * atlas.h;
      const aw = (maxu - minu) * atlas.w, ah = (maxv - minv) * atlas.h;
      const img = Buffer.alloc(W * H * 4);
      for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
        const sx = Math.min(atlas.w - 1, Math.floor(ax + (x + 0.5) * aw / W));
        const sy = Math.min(atlas.h - 1, Math.floor(ay + (y + 0.5) * ah / H));
        atlas.rgba.copy(img, (y * W + x) * 4, (sy * atlas.w + sx) * 4, (sy * atlas.w + sx) * 4 + 4);
      }
      // pivot = build origin (0,0)
      const px = Math.round(-minx), py = Math.round(-miny);
      const info = { symbol: sname, frame: fr.num, width: W, height: H, pivot_px: [px, py] };
      writePng(path.join(outdir, `${sname}-${fr.num}.png`), W, H, img);
      const marked = Buffer.from(img);
      for (let d = -6; d <= 6; d++) {
        for (const [x, y] of [[px + d, py], [px, py + d]]) {
          if (x >= 0 && y >= 0 && x < W && y < H) { const o = (y * W + x) * 4; marked[o] = 255; marked[o + 1] = 0; marked[o + 2] = 0; marked[o + 3] = 255; }
        }
      }
      writePng(path.join(outdir, `${sname}-${fr.num}_pivot.png`), W, H, marked);
      console.log(JSON.stringify(info));
    }
  }
}

// Cuts one icon out of an inventoryimages atlas using its .xml
function cutIcon(texFile, xmlFile, name, out) {
  const atlas = readKtex(texFile);
  const xml = fs.readFileSync(xmlFile, 'utf8');
  const re = new RegExp('<Element name="' + name.replace('.', '\\.') + '"([^>]*)/>');
  const m = xml.match(re);
  if (!m) throw new Error('icon not found: ' + name);
  const attr = k => parseFloat(m[1].match(new RegExp(k + '="([^"]+)"'))[1]);
  const u1 = attr('u1'), u2 = attr('u2'), v1 = attr('v1'), v2 = attr('v2');
  const x0 = Math.round(u1 * atlas.w), x1 = Math.round(u2 * atlas.w);
  const y0 = Math.round((1 - v2) * atlas.h), y1 = Math.round((1 - v1) * atlas.h);
  const W = x1 - x0, H = y1 - y0;
  const img = Buffer.alloc(W * H * 4);
  for (let y = 0; y < H; y++) atlas.rgba.copy(img, y * W * 4, ((y0 + y) * atlas.w + x0) * 4, ((y0 + y) * atlas.w + x1) * 4);
  writePng(out, W, H, img);
  console.log(name + ' ' + W + 'x' + H);
}

module.exports = { readKtex, writePng, readBuild };

if (require.main === module) {
  const args = process.argv.slice(2);
  if (args[0] === '--build') cutBuild(args[1], args[2]);
  else if (args[0] === '--icon') cutIcon(args[1], args[2], args[3], args[4]);
  else { const t = readKtex(args[0]); writePng(args[1], t.w, t.h, t.rgba); console.log(t.w + 'x' + t.h); }
}

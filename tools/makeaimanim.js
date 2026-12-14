// Builds the Don't Stop Shooting aim pose: a copy of the vanilla "channelcast" (held item) pose in
// which the arm holding the gun is straight and points where the character looks.
//
//   node makeaimanim.js <out.zip>
//
// Anims are renamed channelcast_* -> spellgun_aim_* (the mod swaps the names at runtime).
// Gun art for this pose must be drawn vertical, muzzle up (the vanilla convention for held items).
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const L = require('./animlib');

const GAME = "C:/Program Files (x86)/Steam/steamapps/common/Don't Starve Together/data/anim/";

// Per facing: arm direction on screen in degrees (0 = right, 90 = down), and how much the arm is
// squashed along that direction (1 = not at all). A facing left out keeps the vanilla pose.
const FACINGS = {
  5: { dir: 0, squash: 1 },  // side (left is the same anim mirrored)
  8: { dir: 65, squash: 1 }, // facing the camera: down and a bit outward, so the arm clears the body
  // 2 (facing away): vanilla raised arm, the gun stays visible beside the head
};

// How far into the pose each anim is, per frame (0 = vanilla arm, 1 = straight arm)
const BLEND = {
  channelcast_idle_pre: (i, n) => (i + 1) / n,
  channelcast_idle: () => 1,
  channelcast_idle_pst: (i, n) => 1 - (i + 1) / n,
  channelcast_walk_pre: () => 1,
  channelcast_walk: () => 1,
  channelcast_walk_pst: () => 1,
};

const H = n => L.kleiHash(n);
const ARM = new Set(['arm_upper', 'arm_upper_skin', 'arm_lower', 'arm_lower_cuff', 'hand', 'swap_object'].map(H));
const ang = (x, y) => Math.atan2(y, x);
const wrap = a => { while (a > Math.PI) a -= 2 * Math.PI; while (a < -Math.PI) a += 2 * Math.PI; return a; };

// world = M * local + t, with M = [a c; b d]
function rotateAbout(e, cx, cy, th) {
  const c = Math.cos(th), s = Math.sin(th);
  const [a, b, cc, d, tx, ty] = e.m;
  const na = c * a - s * b, nb = s * a + c * b, nc = c * cc - s * d, nd = s * cc + c * d;
  const dx = tx - cx, dy = ty - cy;
  e.m = [na, nb, nc, nd, cx + c * dx - s * dy, cy + s * dx + c * dy];
}

function squashAbout(e, cx, cy, ux, uy, f) {
  // P = I + (f - 1) u u^T
  const k = f - 1, p00 = 1 + k * ux * ux, p01 = k * ux * uy, p11 = 1 + k * uy * uy;
  const [a, b, c, d, tx, ty] = e.m;
  const dx = tx - cx, dy = ty - cy;
  e.m = [p00 * a + p01 * b, p01 * a + p11 * b, p00 * c + p01 * d, p01 * c + p11 * d, cx + p00 * dx + p01 * dy, cy + p01 * dx + p11 * dy];
}

function straightenFrame(frame, facing, w) {
  const cfg = FACINGS[facing];
  if (!cfg || w <= 0) return;
  const gun = frame.elements.find(e => e.sym === H('swap_object'));
  if (!gun) return;
  const group = frame.elements.filter(e => e.layer === gun.layer && ARM.has(e.sym));
  const pick = n => group.filter(e => e.sym === H(n));
  const upper = pick('arm_upper')[0], lower = pick('arm_lower')[0], hand = pick('hand')[0];
  if (!upper || !lower || !hand) return;
  const target = cfg.dir * Math.PI / 180;
  const T = e => [e.m[4], e.m[5]];

  // 1) upper arm around the shoulder
  let [sx, sy] = T(upper), [ex, ey] = T(lower);
  const th1 = wrap(target - ang(ex - sx, ey - sy)) * w;
  for (const e of group) rotateAbout(e, sx, sy, th1);
  // 2) forearm around the elbow
  [ex, ey] = T(lower);
  let [wx, wy] = T(hand);
  const th2 = wrap(target - ang(wx - ex, wy - ey)) * w;
  for (const e of [...pick('arm_lower'), ...pick('arm_lower_cuff'), hand, gun]) rotateAbout(e, ex, ey, th2);
  // 3) hand along the arm (its image runs along local +y)
  [wx, wy] = T(hand);
  const th3 = wrap(target - ang(hand.m[2], hand.m[3])) * w;
  for (const e of [hand, gun]) rotateAbout(e, wx, wy, th3);
  // 4) gun: always picture frame 0 (every held-item build has it: the plain upright view;
  //    vanilla pipes have no frame 6 and would vanish facing the camera).
  //    Its local "up" (0,-1) is the muzzle, turn it along the arm around the grip.
  gun.frame = 0;
  const th4 = wrap(target - ang(-gun.m[2], -gun.m[3])) * w;
  rotateAbout(gun, gun.m[4], gun.m[5], th4);
  // 5) foreshortening toward / away from the camera
  const f = 1 + (cfg.squash - 1) * w;
  if (f !== 1) for (const e of group) squashAbout(e, sx, sy, Math.cos(target), Math.sin(target), f);
}

function build() {
  const src = L.parseAnim(L.readZip(GAME + 'player_channelcast_basic.zip')['anim.bin']);
  const anims = [];
  for (const a of src.anims) {
    const blend = BLEND[a.name];
    if (!blend) continue;
    const copy = JSON.parse(JSON.stringify(a));
    copy.name = a.name.replace('channelcast_', 'spellgun_aim_');
    copy.frames.forEach((f, i) => straightenFrame(f, a.facing, blend(i, copy.frames.length)));
    anims.push(copy);
  }
  return { version: src.version, anims, names: src.names };
}

// minimal zip writer (deflate)
const CRC = (() => { const t = []; for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
function crc32(buf) { let c = 0xffffffff; for (const v of buf) c = CRC[(c ^ v) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }
function zipOne(name, data) {
  const comp = zlib.deflateRawSync(data, { level: 9 }), crc = crc32(data), nb = Buffer.from(name, 'latin1');
  const lh = Buffer.alloc(30);
  lh.writeUInt32LE(0x04034b50, 0); lh.writeUInt16LE(20, 4); lh.writeUInt16LE(8, 8); lh.writeUInt16LE(0x21, 12);
  lh.writeUInt32LE(crc, 14); lh.writeUInt32LE(comp.length, 18); lh.writeUInt32LE(data.length, 22); lh.writeUInt16LE(nb.length, 26);
  const ch = Buffer.alloc(46);
  ch.writeUInt32LE(0x02014b50, 0); ch.writeUInt16LE(20, 4); ch.writeUInt16LE(20, 6); ch.writeUInt16LE(8, 10); ch.writeUInt16LE(0x21, 14);
  ch.writeUInt32LE(crc, 16); ch.writeUInt32LE(comp.length, 20); ch.writeUInt32LE(data.length, 24); ch.writeUInt16LE(nb.length, 28);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0); end.writeUInt16LE(1, 8); end.writeUInt16LE(1, 10);
  end.writeUInt32LE(46 + nb.length, 12); end.writeUInt32LE(30 + nb.length + comp.length, 16);
  return Buffer.concat([lh, nb, comp, ch, nb, end]);
}

module.exports = { build, straightenFrame, FACINGS };

if (require.main === module) {
  const out = process.argv[2];
  if (!out) { console.log('usage: node makeaimanim.js <out.zip>'); process.exit(1); }
  const anim = build();
  fs.mkdirSync(path.dirname(path.resolve(out)), { recursive: true });
  fs.writeFileSync(out, zipOne('anim.bin', L.writeAnim(anim)));
  console.log(out + ': ' + anim.anims.map(a => a.name + '/' + a.facing).join(' '));
}

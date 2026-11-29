const fs = require('fs');
const zlib = require('zlib');

const size = 1024;
const SS = 3; // supersampling factor
const W = size * SS;

function smoothstep(edge0, edge1, x) {
  const t = Math.max(0, Math.min(1, (x - edge0) / (edge1 - edge0)));
  return t * t * (3 - 2 * t);
}

function roundedRectSDF(x, y, cx, cy, halfW, halfH, radius) {
  const dx = Math.abs(x - cx) - (halfW - radius);
  const dy = Math.abs(y - cy) - (halfH - radius);
  const ox = Math.max(dx, 0), oy = Math.max(dy, 0);
  return Math.sqrt(ox * ox + oy * oy) + Math.min(Math.max(dx, dy), 0) - radius;
}

const crcTable = (() => {
  const table = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c >>> 0;
  }
  return table;
})();

function crc32(buf) {
  let c = 0xffffffff;
  for (const b of buf) c = crcTable[(c ^ b) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length);
  const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body));
  return Buffer.concat([len, body, crc]);
}

function encodePNG(rgba, w, h) {
  const raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) {
    raw[y * (w * 4 + 1)] = 0;
    rgba.copy(raw, y * (w * 4 + 1) + 1, y * w * 4, (y + 1) * w * 4);
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0);
  ihdr.writeUInt32BE(h, 4);
  ihdr[8] = 8; ihdr[9] = 6; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw, { level: 9 })),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}

function render(background, barsScale) {
  const out = Buffer.alloc(size * size * 4);
  const moss = [47, 107, 255];
  const cream = [243, 240, 231];
  const bars = [
    [320, 170, 46], [448, 290, 46], [576, 400, 46], [704, 290, 46], [832, 170, 46],
  ];
  // x center, half height, corner radius; width is 84
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      let r = 0, g = 0, b = 0, a = 0;
      for (let sy = 0; sy < SS; sy++) {
        for (let sx = 0; sx < SS; sx++) {
          const px = x + (sx + 0.5) / SS;
          const py = y + (sy + 0.5) / SS;
          let cr = 0, cg = 0, cb = 0, ca = 0;
          if (background) {
            const d = roundedRectSDF(px, py, 512, 512, 480, 480, 210);
            const alpha = 1 - smoothstep(-1.0, 0.8, d);
            if (alpha > 0) {
              cr = moss[0]; cg = moss[1]; cb = moss[2]; ca = alpha;
            }
          }
          for (const [bx, halfH, rad] of bars) {
            const usableHalfH = halfH * barsScale;
            const scaledX = 512 + (bx - 512) * barsScale;
            const d = roundedRectSDF(px, py, scaledX, 512, 42, usableHalfH, rad);
            const alpha = 1 - smoothstep(-1.0, 0.8, d);
            if (alpha > 0) {
              const na = alpha + ca * (1 - alpha);
              cr = (cream[0] * alpha + cr * ca * (1 - alpha)) / (na || 1);
              cg = (cream[1] * alpha + cg * ca * (1 - alpha)) / (na || 1);
              cb = (cream[2] * alpha + cb * ca * (1 - alpha)) / (na || 1);
              ca = na;
            }
          }
          r += cr * ca; g += cg * ca; b += cb * ca; a += ca;
        }
      }
      const n = SS * SS;
      const alpha = a / n;
      const idx = (y * size + x) * 4;
      if (alpha > 0) {
        out[idx] = Math.round(r / a);
        out[idx + 1] = Math.round(g / a);
        out[idx + 2] = Math.round(b / a);
      }
      out[idx + 3] = Math.round(alpha * 255);
    }
  }
  return encodePNG(out, size, size);
}

fs.writeFileSync('assets/icon/icon.png', render(true, 1.0));
fs.writeFileSync('assets/icon/icon_foreground.png', render(false, 0.62));
console.log('icons written');

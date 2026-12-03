import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { encodePng } from '../../ra2pipe/art_lib.mjs';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const PROBE_DIR = path.join(ROOT, 'refs/cnc4-gdi/hud_apt_probe');
const OUT_DIR = path.join(ROOT, 'iron_tide/assets/cnc4/gdi/ui/powers_hud');
fs.mkdirSync(OUT_DIR, { recursive: true });

function readPng(p) {
  const b = fs.readFileSync(p);
  let pos = 8, w = 0, h = 0, idats = [];
  while (pos < b.length) {
    const len = b.readUInt32BE(pos), type = b.subarray(pos + 4, pos + 8).toString('ascii');
    if (type === 'IHDR') { w = b.readUInt32BE(pos + 8); h = b.readUInt32BE(pos + 12); }
    else if (type === 'IDAT') idats.push(b.subarray(pos + 8, pos + 8 + len));
    pos += 12 + len;
  }
  const raw = zlib.inflateSync(Buffer.concat(idats));
  const rgba = new Uint8Array(w * h * 4);
  const stride = w * 4;
  for (let y = 0; y < h; y++) {
    const f = raw[y * (stride + 1)];
    const srcOff = y * (stride + 1) + 1, dstOff = y * stride;
    for (let x = 0; x < stride; x++) {
      const v = raw[srcOff + x];
      const a = x >= 4 ? rgba[dstOff + x - 4] : 0;
      const up = y > 0 ? rgba[dstOff - stride + x] : 0;
      const ul = (x >= 4 && y > 0) ? rgba[dstOff - stride + x - 4] : 0;
      let r = v;
      if (f === 1) r = (v + a) & 255;
      else if (f === 2) r = (v + up) & 255;
      else if (f === 3) r = (v + ((a + up) >> 1)) & 255;
      else if (f === 4) {
        const pa = Math.abs(up - ul), pb = Math.abs(a - ul), pc = Math.abs(a + up - 2 * ul);
        r = (v + (pa <= pb && pa <= pc ? a : (pb <= pc ? up : ul))) & 255;
      }
      rgba[dstOff + x] = r;
    }
  }
  return { w, h, rgba };
}

function crop(img, x, y, w, h) {
  const out = new Uint8Array(w * h * 4);
  for (let row = 0; row < h; row++) {
    const src = ((y + row) * img.w + x) * 4;
    out.set(img.rgba.subarray(src, src + w * 4), row * w * 4);
  }
  return { w, h, rgba: out };
}

function saveCrop(name, img, x, y, w, h) {
  const c = crop(img, x, y, w, h);
  fs.writeFileSync(path.join(OUT_DIR, name), encodePng(c.w, c.h, c.rgba));
  console.log('WROTE', name, c.w + 'x' + c.h);
}

const cm = readPng(path.join(PROBE_DIR, 'apt_TacticalHUDCommandModeBar_001.png'));
const sb = readPng(path.join(PROBE_DIR, 'apt_StandardCommandButton_001.png'));
const mc = readPng(path.join(PROBE_DIR, 'apt_TacticalHUDMainCommandBar_001.png'));

// 1. GDI 原版冰蓝全息刻度网格大框（完整左侧主面板，x=0..199, y=215..424）
saveCrop('panel_frame.png', cm, 0, 215, 200, 210);

// 2. GDI 原版按钮切角边框（冰蓝正常/悬停态 & 金黄扫描线瞄准态）
saveCrop('slot_blue.png', sb, 56, 0, 56, 56);
saveCrop('slot_gold.png', sb, 0, 0, 56, 56);

// 3. GDI 原版冰蓝扫描线切角按钮（用于收起/展开按钮）
saveCrop('toggle_btn.png', mc, 370, 326, 53, 30);

// 4. GDI 原版蓝色能量闪电图标
saveCrop('energy_bolt.png', mc, 488, 60, 19, 26);

// 5. GDI 原版能量条底槽（来自 MainCommandBar 底部深蓝圆角槽位）与亮蓝能量填充条
saveCrop('energy_bg.png', mc, 64, 396, 188, 26);
saveCrop('energy_fill.png', mc, 375, 333, 42, 16);

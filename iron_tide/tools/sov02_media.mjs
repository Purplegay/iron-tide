// Extract SOV02SMD retail voices and S02_F00E.bik from Steam YR installation.
// Usage: node tools/sov02_media.mjs GAME_DIR [FFMPEG_EXE]
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { YrSource, sha256 } from '../../ra2pipe/lib/yr_source.mjs';

const [dir, ffmpeg] = process.argv.slice(2);
if (!dir) throw Error('Usage: node tools/sov02_media.mjs GAME_DIR [FFMPEG_EXE]');
const src = new YrSource(dir);
const archive = src.loose('movmd03.mix');
src.indexMix(archive.data, archive.source, 0);

const outVideo = 'assets/ra2/sov02';
const outAudio = 'assets/ra2/sfx/sov02';
fs.mkdirSync(outVideo, { recursive: true });
fs.mkdirSync(outAudio, { recursive: true });

// Pure JS IMA ADPCM -> PCM16 WAV decoder (handles both PCM16 & IMA ADPCM 0x0011 WAVs)
const IMA_STEP = [7,8,9,10,11,12,13,14,16,17,19,21,23,25,28,31,34,37,41,45,50,55,60,66,73,80,88,97,107,118,130,143,157,173,190,209,230,253,279,307,337,371,408,449,494,544,598,658,724,796,876,963,1060,1166,1282,1411,1552,1707,1878,2066,2272,2499,2749,3024,3327,3660,4026,4428,4871,5358,5894,6484,7132,7845,8630,9493,10442,11487,12635,13899,15289,16818,18500,20350,22385,24623,27086,29794,32767];
const IMA_IDX = [-1,-1,-1,-1,2,4,6,8];

function toPcm16Wav(buf) {
  if (buf.toString('ascii', 0, 4) !== 'RIFF' || buf.toString('ascii', 8, 12) !== 'WAVE') {
    throw Error('Not a RIFF WAVE file');
  }
  let pos = 12, fmt = null, data = null;
  while (pos + 8 <= buf.length) {
    const id = buf.toString('ascii', pos, pos + 4);
    const len = buf.readUInt32LE(pos + 4);
    pos += 8;
    if (id === 'fmt ') {
      fmt = {
        tag: buf.readUInt16LE(pos),
        ch: buf.readUInt16LE(pos + 2),
        rate: buf.readUInt32LE(pos + 4),
        blockAlign: buf.readUInt16LE(pos + 12),
        bits: buf.readUInt16LE(pos + 14)
      };
    } else if (id === 'data') {
      data = buf.subarray(pos, pos + len);
    }
    pos += len + (len & 1);
  }
  if (!fmt || !data) throw Error('Malformed WAV');
  if (fmt.tag === 1) return buf; // already PCM
  if (fmt.tag !== 0x11) throw Error('Unsupported WAV format tag: ' + fmt.tag);
  const samples = [];
  const blockSize = fmt.blockAlign;
  if (fmt.ch === 1) {
    for (let off = 0; off + 4 <= data.length; off += blockSize) {
      const end = Math.min(off + blockSize, data.length);
      let pred = data.readInt16LE(off);
      let idx = Math.min(88, data[off + 2]);
      samples.push(pred);
      for (let i = off + 4; i < end; i++) {
        const b = data[i];
        for (const nib of [b & 0x0f, (b >> 4) & 0x0f]) {
          const step = IMA_STEP[idx];
          let diff = step >> 3;
          if (nib & 1) diff += step >> 2;
          if (nib & 2) diff += step >> 1;
          if (nib & 4) diff += step;
          pred = Math.max(-32768, Math.min(32767, pred + ((nib & 8) ? -diff : diff)));
          idx = Math.max(0, Math.min(88, idx + IMA_IDX[nib & 7]));
          samples.push(pred);
        }
      }
    }
  } else {
    throw Error('Unsupported channel count for IMA ADPCM: ' + fmt.ch);
  }
  const pcmLen = samples.length * 2;
  const out = Buffer.alloc(44 + pcmLen);
  out.write('RIFF', 0);
  out.writeUInt32LE(36 + pcmLen, 4);
  out.write('WAVEfmt ', 8);
  out.writeUInt32LE(16, 16);
  out.writeUInt16LE(1, 20);
  out.writeUInt16LE(fmt.ch, 22);
  out.writeUInt32LE(fmt.rate, 24);
  out.writeUInt32LE(fmt.rate * fmt.ch * 2, 28);
  out.writeUInt16LE(fmt.ch * 2, 32);
  out.writeUInt16LE(16, 34);
  out.write('data', 36);
  out.writeUInt32LE(pcmLen, 40);
  for (let i = 0; i < samples.length; i++) out.writeInt16LE(samples[i], 44 + i * 2);
  return out;
}

const voiceNames = [
  'xs2so01', 'xs2so02', 'xs2so03', 'xs2so04', 'xs2so06',
  'csof120', 'csof038', 'csofu71', 'csofu31', 'csofu86'
];
const voices = {};
for (const name of voiceNames) {
  const file = name + '.wav';
  const hit = src.read(file);
  if (!hit) throw Error('Missing voice ' + file);
  const pcm = toPcm16Wav(hit.data);
  fs.writeFileSync(path.join(outAudio, file), pcm);
  const dur = (pcm.readUInt32LE(40) / pcm.readUInt32LE(28)).toFixed(2);
  voices[name] = { source: hit.source, sha256: sha256(hit.data), duration_s: Number(dur) };
}

const clips = {};
for (const id of ['S02_F00E']) {
  const hit = src.read(id + '.bik');
  if (!hit) throw Error('Missing movie ' + id);
  clips[id] = { source: hit.source, sha256: sha256(hit.data), size: hit.data.length };
  if (ffmpeg) {
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'it-sov02-media-'));
    const input = path.join(tmp, id + '.bik');
    fs.writeFileSync(input, hit.data);
    execFileSync(ffmpeg, ['-hide_banner', '-loglevel', 'error', '-y', '-i', input, '-map', '0:v:0', '-map', '0:a:0', '-c:a', 'libvorbis', '-q:a', '4', '-threads', '2', '-c:v', 'libtheora', '-q:v', '6', `${outVideo}/${id}.ogv`]);
    execFileSync(ffmpeg, ['-hide_banner', '-loglevel', 'error', '-y', '-ss', '36', '-i', `${outVideo}/${id}.ogv`, '-frames:v', '1', '-vf', 'scale=320:-2,setsar=1', '-c:v', 'libwebp', '-quality', '86', `assets/ui/cg_gallery/${id}.webp`]);
    clips[id].converted = true;
  } else {
    clips[id].converted = fs.existsSync(`${outVideo}/${id}.ogv`);
  }
}

fs.writeFileSync('data/ra2/sov02_media.json', JSON.stringify({ clips, voices }, null, 2) + '\n');
console.log(JSON.stringify({ clips, voices }, null, 2));

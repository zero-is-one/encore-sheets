// Rebuilds the launch video, wide and tall. See the README.
//   node tool/launch_video/build.mjs            everything
//   node tool/launch_video/build.mjs stills     only that step, or several
//   node tool/launch_video/build.mjs capture:ink   film only one scene again
import {execFileSync, spawnSync} from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import {tall} from './layout_tall.mjs';
import {render} from './render.mjs';

process.chdir(path.join(import.meta.dirname, '../..'));
const src = 'tool/launch_video', out = 'build/launch_video';
const FRAMES = 700, FPS = 30, POSTER = 185;
const VIDEOS = [
  {name: 'launch', page: 'scene.html', width: 1920, height: 1080, tile: '4x4'},
  {name: 'launch-tall', page: 'scene-tall.html', width: 1080, height: 1920, tile: '8x2'},
];
// A look at every scene, and at the changes between them.
const STILLS = [20, 45, 70, 90, 130, 175, 190, 230, 270, 298, 330, 380, 430, 480, 560, 660];

function run(command) {
  console.log('>', command);
  const done = spawnSync(command, {shell: true, stdio: 'inherit'});
  if (done.status) throw new Error(`Failed: ${command}`);
}

/** FFMPEG if set, else the first one on PATH that is new enough. */
let found;
function ffmpegPath() {
  if (found) return found;
  const exe = process.platform === 'win32' ? 'ffmpeg.exe' : 'ffmpeg';
  const all = process.env.FFMPEG ? [process.env.FFMPEG]
    : process.env.PATH.split(path.delimiter).map((d) => path.join(d, exe));
  found = all.find((f) => {
    if (!fs.existsSync(f)) return false;
    const {stdout = ''} = spawnSync(f, ['-hide_banner', '-version'], {encoding: 'utf8'});
    const major = /version n?(\d+)\./.exec(stdout)?.[1];
    return stdout.includes('--enable-libx264') && (!major || +major >= 4);
  });
  if (!found) throw new Error('No ffmpeg 4 or later with x264 found. Set FFMPEG to its path.');
  return found;
}
const ffmpeg = (...args) => execFileSync(ffmpegPath(), ['-v', 'error', '-y', ...args], {stdio: 'inherit'});

const SCENES = ['turn', 'turns', 'phone', 'android', 'ink', 'setlist', 'tall_setlist'];

/** Films the app's screens: all of them, or one scene. */
function capture(scene) {
  run('fvm flutter pub get');
  run('fvm flutter gen-l10n');
  if (scene && !SCENES.includes(scene)) throw new Error(`No scene "${scene}". Scenes: ${SCENES.join(', ')}`);
  if (!scene) fs.rmSync(`${out}/frames`, {recursive: true, force: true});
  // One run each, so a scene that fails can be filmed again by itself.
  for (const s of scene ? [scene] : SCENES) {
    run(`fvm flutter test ${src}/capture_test.dart --plain-name film:${s}.`);
  }
}

/** Writes the notes, plays them on the app's piano, adds the room. */
function music() {
  run(`node ${src}/notes.mjs`);
  run(`fvm flutter test ${src}/piano_test.dart`);
  run(`node ${src}/room.mjs`);
  const raw = ['-f', 'f32le', '-ar', '44100', '-ac', '2', '-i', `${out}/audio.f32`];
  const tone = 'highpass=f=30,lowpass=f=6500';
  const {stderr} = spawnSync(ffmpegPath(), [...raw, '-af', `${tone},ebur128`, '-f', 'null', '-'], {encoding: 'utf8'});
  const loudness = +[...stderr.matchAll(/I:\s+(-?[\d.]+) LUFS/g)].at(-1)[1];
  const gain = (-18 - loudness).toFixed(2);
  ffmpeg(...raw, '-af', `${tone},volume=${gain}dB,aresample=192000,` +
    'alimiter=limit=0.8:level=0:attack=4:release=80,aresample=48000',
    '-c:a', 'pcm_s16le', `${out}/audio.wav`);
}

/** Puts the pages beside the frames they show. */
function pages() {
  // The sheets of the opening pile.
  ['0001', '0020', '0045', '0085'].forEach((f, i) =>
    fs.copyFileSync(`${out}/frames/turns/${f}.png`, `${out}/frames/p${i + 1}.png`));
  // Where the setlist was tapped. Its film starts 11 frames into the scene.
  const taps = (scene) => Object.entries(JSON.parse(fs.readFileSync(`${out}/frames/${scene}.json`, 'utf8')))
    .map(([f, [x, y]]) => [+f + 11, x, y]);
  fs.writeFileSync(`${out}/taps.js`,
    `const TAPS=${JSON.stringify({wide: taps('setlist'), tall: taps('tall_setlist')})};\n`);
  const wide = fs.readFileSync(`${src}/scene.html`, 'utf8').replaceAll('\r\n', '\n');
  fs.writeFileSync(`${out}/scene.html`, wide);
  fs.writeFileSync(`${out}/scene-tall.html`, tall(wide));
}

/** A contact sheet of each video. Red marks what apps cover on the tall one. */
async function stills() {
  pages();
  for (const v of VIDEOS) {
    const dir = `${out}/stills-${v.name}`;
    await render({...v, page: `${out}/${v.page}`, dir, frames: STILLS});
    fs.writeFileSync(`${dir}/list.txt`,
      STILLS.map((f) => `file '${String(f).padStart(4, '0')}.jpg'\n`).join(''));
    const zones = v.height > v.width
      ? 'drawbox=y=0:h=250:w=iw:color=red@.25:t=fill,drawbox=y=1536:h=384:w=iw:color=red@.25:t=fill,' +
        'drawbox=x=940:y=960:w=140:h=576:color=red@.25:t=fill,' : '';
    ffmpeg('-f', 'concat', '-i', `${dir}/list.txt`,
      '-vf', `${zones}scale=${v.width / 4}:-1,tile=${v.tile}:padding=8`, '-frames:v', '1', `${out}/check-${v.name}.png`);
    console.log(`Look at ${out}/check-${v.name}.png`);
  }
}

/** Draws every frame and joins them with the music. */
async function video() {
  pages();
  for (const v of VIDEOS) {
    console.log(`Drawing ${v.name}: ${FRAMES} frames`);
    const dir = `${out}/drawn-${v.name}`;
    await render({...v, page: `${out}/${v.page}`, dir, frames: Array.from({length: FRAMES}, (_, i) => i)});
    // The cover picture is also the first frame: some apps show that one.
    fs.copyFileSync(`${dir}/${String(POSTER).padStart(4, '0')}.jpg`, `${out}/${v.name}.jpg`);
    fs.copyFileSync(`${out}/${v.name}.jpg`, `${dir}/0000.jpg`);
    ffmpeg('-framerate', `${FPS}`, '-i', `${dir}/%04d.jpg`, '-i', `${out}/audio.wav`,
      '-vf', 'scale=in_range=pc:out_range=tv:out_color_matrix=bt709,format=yuv420p',
      '-c:v', 'libx264', '-preset', 'slow', '-crf', '16',
      '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-color_range', 'tv',
      '-c:a', 'aac', '-b:a', '256k', '-movflags', '+faststart', '-t', `${FRAMES / FPS}`, `${out}/${v.name}.mp4`);
    console.log(`Made ${out}/${v.name}.mp4`);
  }
}

/** Puts a smaller copy of the wide video on the website. */
function web() {
  const to = 'website/video';
  fs.mkdirSync(to, {recursive: true});
  // Its colors and size stay the same; only the compression is stronger.
  ffmpeg('-i', `${out}/launch.mp4`, '-c:v', 'libx264', '-preset', 'veryslow', '-crf', '23',
    '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart', `${to}/launch.mp4`);
  ffmpeg('-i', `${out}/launch.jpg`, '-q:v', '4', `${to}/launch.jpg`);
  console.log(`Made ${to}/launch.mp4. Commit it to publish it.`);
}

const steps = {capture, music, stills, video, web};
const asked = process.argv.slice(2);
// The website changes only when asked, once the video has been looked at.
for (const step of asked.length ? asked : ['capture', 'music', 'stills', 'video']) {
  const [name, scene] = step.split(':');
  if (!steps[name]) throw new Error(`No step "${name}". Steps: ${Object.keys(steps).join(', ')}`);
  fs.mkdirSync(out, {recursive: true});
  await steps[name](scene);
}

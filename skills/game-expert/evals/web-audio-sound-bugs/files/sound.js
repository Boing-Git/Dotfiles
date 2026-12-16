// Sound: tiny synthesized blips plus a generated soundtrack (Web Audio).
let audio = null, sfxBus = null, masterBus = null;
function buses() {
  if (masterBus) return;
  masterBus = audio.createDynamicsCompressor();
  masterBus.threshold.value = -10;
  masterBus.knee.value = 6;
  masterBus.ratio.value = 12;
  masterBus.attack.value = 0.003;
  masterBus.release.value = 0.25;
  masterBus.connect(audio.destination);
  sfxBus = audio.createGain();
  sfxBus.gain.value = 3.5; // players asked for louder sound
  sfxBus.connect(masterBus);
}
function tone(freq, { at = 0, dur = 0.12, type = 'sine', vol = 0.15, slide = 0 } = {}) {
  const t = audio.currentTime + at;
  const osc = audio.createOscillator(), gain = audio.createGain();
  osc.type = type;
  osc.frequency.setValueAtTime(freq, t);
  if (slide) osc.frequency.exponentialRampToValueAtTime(freq * slide, t + dur);
  gain.gain.setValueAtTime(0.0001, t);
  gain.gain.exponentialRampToValueAtTime(vol, t + 0.01);
  gain.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  osc.connect(gain).connect(sfxBus);
  osc.start(t);
  osc.stop(t + dur + 0.02);
}
const chord = (freqs, gap, opts) => freqs.forEach((f, i) => tone(f, { ...opts, at: i * gap }));
const SOUNDS = {
  step: () => tone(500 + Math.random() * 80, { dur: 0.05, type: 'triangle', vol: 0.04 }),
  bump: () => tone(120, { dur: 0.12, type: 'square', vol: 0.05, slide: 0.6 }),
  pickup: () => chord([660, 880, 1320], 0.06, { dur: 0.14, type: 'triangle', vol: 0.1 }),
  win: () => chord([523, 659, 784, 1047, 1319, 1568], 0.07, { dur: 0.5, type: 'triangle', vol: 0.12 }),
};
function ensureAudio() {
  if (!audio && navigator.userActivation && !navigator.userActivation.hasBeenActive) return null;
  try {
    if (!audio) {
      audio = new (window.AudioContext || window.webkitAudioContext)();
      audio.addEventListener('statechange', () => { if (audio.state !== 'running') audio.resume().catch(() => {}); });
    }
    if (audio.state !== 'running') audio.resume().catch(() => {});
    buses();
    return audio;
  } catch { return null; }
}
const unlockAudio = () => {
  if (!ensureAudio()) return;
  if (audio.state === 'running') for (const ev of ['pointerdown', 'touchend', 'keydown', 'click']) removeEventListener(ev, unlockAudio, true);
};
for (const ev of ['pointerdown', 'touchend', 'keydown', 'click']) addEventListener(ev, unlockAudio, true);
function sfx(name, arg) {
  if (!settings.sound || !ensureAudio()) return;
  const play = () => { try { SOUNDS[name](arg); } catch { /* ignore */ } };
  // Scheduling on a stalled clock bunches sounds up, so wait for it to run.
  if (audio.state === 'running') play(); else audio.resume().then(play, () => {});
}

// ---------- Music ----------
const music = { gain: null, filter: null, nextBar: 0, bar: 0, level: 0, duckUntil: 0, lastTick: 0 };
const CHORDS = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]];
const BAR_S = 4;
const hz = (m) => 440 * 2 ** ((m - 69) / 12);
function voice(dest, freq, t, dur, vol) {
  const osc = audio.createOscillator(), g = audio.createGain();
  osc.frequency.setValueAtTime(freq, t);
  g.gain.setValueAtTime(0.0001, t);
  g.gain.exponentialRampToValueAtTime(vol, t + 0.5);
  g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  osc.connect(g).connect(dest);
  osc.start(t);
  osc.stop(t + dur + 0.05);
}
// Called from the requestAnimationFrame loop.
function musicTick(now) {
  if (now - music.lastTick < 120) return;
  music.lastTick = now;
  const playing = settings.music && !document.hidden && !game.paused;
  if (!playing && !music.gain) return;
  const a = ensureAudio();
  if (!a) return;
  if (!music.gain) {
    music.gain = a.createGain(); music.gain.gain.value = 0;
    music.filter = a.createBiquadFilter(); music.filter.type = 'lowpass'; music.filter.frequency.value = 800;
    music.filter.connect(music.gain).connect(masterBus);
  }
  const target = playing ? 2 * settings.musicVolume * (now < music.duckUntil ? 0.3 : 1) : 0;
  if (Math.abs(target - music.level) > 0.001) {
    music.gain.gain.setTargetAtTime(target, a.currentTime, 0.6);
    music.level = target;
  }
  if (!playing) { music.nextBar = 0; return; }
  if (music.nextBar < a.currentTime) music.nextBar = a.currentTime + 0.1;
  while (music.nextBar < a.currentTime + 0.6) {
    const t = music.nextBar, chordNotes = CHORDS[music.bar % CHORDS.length];
    for (const m of chordNotes) voice(music.filter, hz(m - 12), t, BAR_S + 0.8, 0.035);
    voice(music.filter, hz(chordNotes[0] - 24), t, BAR_S, 0.07); // bass at 55 Hz
    music.nextBar += BAR_S;
    music.bar++;
  }
}
document.addEventListener('visibilitychange', () => {
  if (document.hidden || !audio) return;
  audio.resume().catch(() => {});
  music.nextBar = 0;
});

// On a win: play the fanfare and let the results ceremony be heard.
function onWin() {
  sfx('win');
  music.duckUntil = performance.now() + 3500;
}

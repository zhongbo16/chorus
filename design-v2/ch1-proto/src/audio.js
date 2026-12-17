// WebAudio-only sound: synthesized rain bed + city hum, and short UI cues. No audio files.
// The context is created on the first user gesture (browsers block autoplay before that).

export class Audio {
  constructor() { this.ctx = null; this.hold = null; }

  start() {
    if (this.ctx) { this.resume(); return; }
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    const ctx = this.ctx = new AC();
    this.master = ctx.createGain(); this.master.gain.value = 0.8; this.master.connect(ctx.destination);

    // 2 s of white noise, looped, feeds both rain layers
    const buf = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate), d = buf.getChannelData(0);
    for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    const src = ctx.createBufferSource(); src.buffer = buf; src.loop = true;

    const hissHP = ctx.createBiquadFilter(); hissHP.type = 'highpass'; hissHP.frequency.value = 1200;
    this.hissLP = ctx.createBiquadFilter(); this.hissLP.type = 'lowpass'; this.hissLP.frequency.value = 7000;
    this.hiss = ctx.createGain(); this.hiss.gain.value = 0.07;
    src.connect(hissHP).connect(this.hissLP).connect(this.hiss).connect(this.master);

    const bodyLP = ctx.createBiquadFilter(); bodyLP.type = 'lowpass'; bodyLP.frequency.value = 500;
    this.body = ctx.createGain(); this.body.gain.value = 0.16;
    src.connect(bodyLP).connect(this.body).connect(this.master);
    src.start();

    // distant city / data-centre hum
    for (const [f, g] of [[55, 0.018], [110, 0.008]]) {
      const o = ctx.createOscillator(), gn = ctx.createGain();
      o.frequency.value = f; gn.gain.value = g; o.connect(gn).connect(this.master); o.start();
    }
  }

  suspend() { this.ctx?.suspend(); }
  resume() { this.ctx?.resume(); }

  // Under a roof the rain is duller and closer: less hiss, more drum.
  setShelter(k) {
    if (!this.ctx) return;
    const t = this.ctx.currentTime;
    this.hissLP.frequency.setTargetAtTime(7000 - 4500 * k, t, 0.3);
    this.hiss.gain.setTargetAtTime(0.07 - 0.03 * k, t, 0.3);
    this.body.gain.setTargetAtTime(0.16 + 0.08 * k, t, 0.3);
  }

  tone(freq, dur, { type = 'sine', gain = 0.12, attack = 0.01, slideTo, delay = 0 } = {}) {
    const ctx = this.ctx; if (!ctx) return;
    const t0 = ctx.currentTime + delay;
    const o = ctx.createOscillator(), g = ctx.createGain();
    o.type = type; o.frequency.setValueAtTime(freq, t0);
    if (slideTo) o.frequency.exponentialRampToValueAtTime(slideTo, t0 + dur);
    g.gain.setValueAtTime(0.0001, t0);
    g.gain.exponentialRampToValueAtTime(gain, t0 + attack);
    g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
    o.connect(g).connect(this.master);
    o.start(t0); o.stop(t0 + dur + 0.05);
  }

  cue(name) {
    if (!this.ctx) return;
    switch (name) {
      case 'ping': this.tone(880, 0.18, { gain: 0.06 }); this.tone(1320, 0.3, { gain: 0.05, delay: 0.12 }); break;
      case 'on': this.tone(300, 0.25, { type: 'triangle', gain: 0.07, slideTo: 900 }); break;
      case 'off': this.tone(900, 0.3, { type: 'triangle', gain: 0.07, slideTo: 220 }); break;
      case 'thermal': this.tone(2400, 0.05, { type: 'square', gain: 0.03 }); this.tone(500, 0.2, { gain: 0.05, slideTo: 1500, delay: 0.03 }); break;
      case 'read': [660, 830, 990].forEach((f, i) => this.tone(f, 0.5, { gain: 0.07, delay: i * 0.09 })); break;
      case 'ledger': this.tone(110, 2.2, { gain: 0.12, attack: 0.05 }); this.tone(165, 2.2, { gain: 0.06, attack: 0.3 }); this.tone(233, 1.8, { gain: 0.04, attack: 0.6, delay: 0.4 }); break;
      case 'sus': this.tone(520, 0.09, { type: 'triangle', gain: 0.05 }); this.tone(520, 0.09, { type: 'triangle', gain: 0.05, delay: 0.16 }); break;
      case 'engage': this.tone(784, 0.35, { gain: 0.06 }); this.tone(1046, 0.5, { gain: 0.05, delay: 0.15 }); break;
      case 'overheat': this.tone(220, 0.8, { type: 'sawtooth', gain: 0.08, slideTo: 70 }); this.tone(6200, 2.6, { gain: 0.02, attack: 0.02 }); break;
      case 'phone': for (let i = 0; i < 3; i++) this.tone(150, 0.14, { type: 'square', gain: 0.05, delay: i * 0.22 }); break;
      case 'fail': [392, 494, 587].forEach((f, i) => this.tone(f, 2.4, { gain: 0.05, attack: 0.4, delay: i * 0.05 })); break;
      case 'talk': this.tone(1500, 0.04, { gain: 0.02 }); break;
    }
  }

  // A sustained tone that rises while E is held on a reading.
  holdTone(frac) {
    const ctx = this.ctx; if (!ctx) return;
    if (frac == null) {
      if (this.hold) { this.hold.g.gain.setTargetAtTime(0.0001, ctx.currentTime, 0.05); this.hold.o.stop(ctx.currentTime + 0.3); this.hold = null; }
      return;
    }
    if (!this.hold) {
      const o = ctx.createOscillator(), g = ctx.createGain();
      o.type = 'sine'; g.gain.value = 0.0001; o.connect(g).connect(this.master); o.start();
      g.gain.setTargetAtTime(0.035, ctx.currentTime, 0.05);
      this.hold = { o, g };
    }
    this.hold.o.frequency.setTargetAtTime(330 + frac * 660, ctx.currentTime, 0.05);
  }
}

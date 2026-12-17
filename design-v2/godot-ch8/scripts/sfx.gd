extends Node
## Procedural sound: rain bed, UI cues and the hold-to-read tone. No audio files (same rule as src/audio.js).

const RATE := 22050

var cues := {}
var rain_p := AudioStreamPlayer.new()
var hold_p := AudioStreamPlayer.new()
var voices: Array[AudioStreamPlayer] = []
var sheltered := false


func _ready():
	rain_p.stream = make_rain()
	rain_p.volume_db = -13.0
	add_child(rain_p)
	hold_p.stream = make_tone(330.0)
	hold_p.volume_db = -22.0
	add_child(hold_p)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		voices.append(p)
	cues = {
		"read": notes([[988.0, 0.08], [1319.0, 0.22]]),
		"ledger": notes([[[220.0, 277.2, 329.6], 1.1]], 0.22),
		"phone": notes([[180.0, 0.12], [0.0, 0.07], [180.0, 0.12], [0.0, 0.4], [180.0, 0.12], [0.0, 0.07], [180.0, 0.12]], 0.3, true),
		"engage": notes([[660.0, 0.12], [880.0, 0.24]], 0.25),
		"sus": notes([[740.0, 0.08]], 0.22),
		"ping": notes([[1568.0, 0.05], [0.0, 0.04], [1568.0, 0.3]], 0.18),
		"off": notes([[440.0, 0.06], [330.0, 0.1]], 0.25),
		"on": notes([[330.0, 0.06], [440.0, 0.1]], 0.25),
		"overheat": notes([[880.0, 0.1], [660.0, 0.1], [440.0, 0.1], [330.0, 0.35]], 0.3),
		"fail": notes([[[261.6, 329.6, 392.0], 1.6]], 0.2),
		"thermal": notes([[1200.0, 0.04]], 0.18),
		"talk": notes([[520.0, 0.04]], 0.15),
	}


func wav(s: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	var b := PackedByteArray()
	b.resize(s.size() * 2)
	for i in s.size():
		b.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 30000.0))
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w

## seq: [[freq or [freqs], seconds]]; freq 0 is a rest. Soft attack, exponential decay.
func notes(seq: Array, vol := 0.35, square := false) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for n in seq:
		var fs: Array = n[0] if n[0] is Array else [n[0]]
		var count := int(float(n[1]) * RATE)
		for i in count:
			var t := float(i) / RATE
			var v := 0.0
			if fs[0] > 0.0:
				for f in fs:
					var ph := sin(TAU * f * t)
					v += (signf(ph) * 0.5 if square else ph) / fs.size()
				v *= minf(1.0, t / 0.008) * exp(-3.2 * t / float(n[1]))
			out.append(v * vol)
	return wav(out)

func make_tone(f: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for i in RATE:
		var t := float(i) / RATE
		out.append(0.3 * sin(TAU * f * t) + 0.08 * sin(TAU * f * 2.0 * t))
	return wav(out, true)

func make_rain() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	var n := RATE * 3
	var lo := 0.0
	var hi := 0.0
	for i in n:
		var w := randf() * 2.0 - 1.0
		lo += (w - lo) * 0.08
		hi += (w - hi) * 0.5
		var drip := (randf() * 2.0 - 1.0) * 0.6 if randf() < 0.0015 else 0.0
		out.append(lo * 0.9 + (hi - lo) * 0.18 + drip)
	# cross-fade the loop seam
	var fade := 2000
	for i in fade:
		var a := float(i) / fade
		out[i] = out[i] * a + out[n - fade + i] * (1.0 - a)
	return wav(out.slice(0, n - fade), true)


## Headless runs (the tests) make no sound: with no audio device the server never releases a finished playback,
## which showed up as "leaked instances" at exit.
var silent := DisplayServer.get_name() == "headless"

func start():
	if silent:
		return
	if not rain_p.playing:
		rain_p.play()
	rain_p.stream_paused = false
	start_beds()
	for n in beds:
		beds[n].stream_paused = false
	for c in chord:
		c[0].stream_paused = false

func suspend():
	rain_p.stream_paused = true
	for n in beds:
		beds[n].stream_paused = true
	for c in chord:
		c[0].stream_paused = true
	hold_tone(-1.0)

func cue(name: String):
	if silent:
		return
	var s = cues.get(name)
	if s == null:
		return
	for p in voices:
		if not p.playing:
			p.stream = s
			p.play()
			return
	voices[0].stream = s
	voices[0].play()

## v in 0..1 while holding a reading; negative stops it.
func hold_tone(v: float):
	if silent:
		return
	if v < 0.0:
		if hold_p.playing:
			hold_p.stop()
		return
	if not hold_p.playing:
		hold_p.play()
	hold_p.pitch_scale = 1.0 + v * 0.8

func set_shelter(s: bool):
	if s != sheltered:
		sheltered = s
		create_tween().tween_property(rain_p, "volume_db", -21.0 if s else -13.0, 0.6)


# ======================================================================== Chapter 8 additions
## Ambience beds by zone (sea and rain on the reef, a hum growing toward the plant, turbine roar, server air),
## the rehearsal hall's chord of many slightly detuned voices that tightens into unison when the copies speak,
## subtitle blips, and the interlude's notes. All synthesised here; levels kept modest.

var beds := {}                # name -> AudioStreamPlayer
var chord: Array = []         # [player, detune ratio]
var chord_tight := 0.0        # seconds left of unison
var note_cache := {}
var blip_cool := 0.0


func ch8_setup():
	cues["copy"] = notes([[[392.0, 392.9, 391.2, 588.0], 0.5]], 0.16)
	for n in ["sea", "hum", "roar", "air"]:
		var p := AudioStreamPlayer.new()
		p.volume_db = -60.0
		add_child(p)
		beds[n] = p
	beds.sea.stream = make_sea()
	beds.hum.stream = make_hum()
	beds.roar.stream = make_roar()
	beds.air.stream = make_air()
	var base := [130.0, 196.0, 261.0, 329.0, 392.0, 523.0]
	for i in base.size():
		var p := AudioStreamPlayer.new()
		p.stream = make_sine(base[i])
		p.volume_db = -60.0
		add_child(p)
		chord.append([p, 1.0 + (0.012 if i % 2 == 0 else -0.009) * (1 + i % 3)])
	for k in ["L", "R"]:
		note_cache[k] = notes([[523.25 if k == "L" else 392.0, 0.9]], 0.22)
		note_cache[k + "q"] = notes([[523.25 if k == "L" else 392.0, 0.9]], 0.09)
	for k in ["yao", "npc", "robot", "o3", "sys", "data", "copy"]:
		var f: float = {"yao": 880.0, "npc": 520.0, "robot": 700.0, "o3": 1175.0, "sys": 660.0, "data": 990.0, "copy": 392.0}[k]
		cues["blip_" + k] = notes([[f, 0.03]], 0.08)


func start_beds():
	if silent:
		return
	for n in beds:
		if not beds[n].playing:
			beds[n].play()
	for c in chord:
		if not c[0].playing:
			c[0].play()


## Called every frame with the zone and the distance to the plant.
func ambience(zone: String, plant_d: float, dt: float):
	var want := {"sea": -60.0, "hum": -60.0, "roar": -60.0, "air": -60.0}
	var outdoors := zone in ["", "seawall", "reef", "shore", "med"]
	if zone in ["", "seawall", "reef", "shore"]:
		want.sea = -17.0
	want.hum = lerpf(-24.0, -44.0, clampf((plant_d - 20.0) / 220.0, 0.0, 1.0))
	match zone:
		"gallery", "med":
			want.hum = -21.0
			want.sea = -30.0 if zone == "gallery" else -60.0
		"turbine":
			want.roar = -15.0
			want.hum = -22.0
		"compute", "room":
			want.air = -21.0 if zone == "compute" else -33.0
			want.hum = -34.0
		"hall":
			want.air = -36.0
			want.hum = -40.0
	for n in beds:
		beds[n].volume_db = move_toward(beds[n].volume_db, want[n], dt * 20.0)
	rain_p.volume_db = move_toward(rain_p.volume_db, -13.0 if outdoors else -40.0, dt * 20.0)
	var in_hall := zone == "hall"
	chord_tight = maxf(0.0, chord_tight - dt)
	for c in chord:
		var p: AudioStreamPlayer = c[0]
		p.volume_db = move_toward(p.volume_db, -31.0 if in_hall else -60.0, dt * 12.0)
		var want_pitch: float = 1.0 if chord_tight > 0.0 else c[1]
		p.pitch_scale = move_toward(p.pitch_scale, want_pitch, dt * 0.02)


func chorus_unison(seconds: float):
	chord_tight = maxf(chord_tight, seconds)


func blip(cls: String):
	if blip_cool > 0.0:
		return
	cue("blip_" + cls)


func score_note(side: String, pred):
	var a: AudioStreamWAV = note_cache[side]
	cue_stream(a)
	if pred != null:
		cue_stream(note_cache[String(pred) + "q"])


func cue_stream(s: AudioStreamWAV):
	if silent:
		return
	for p in voices:
		if not p.playing:
			p.stream = s
			p.play()
			return


func make_sine(f: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for i in RATE:
		var t := float(i) / RATE
		out.append(0.22 * sin(TAU * f * t) + 0.04 * sin(TAU * f * 2.0 * t))
	return wav(out, true)


func make_hum() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for i in RATE:
		var t := float(i) / RATE
		out.append(0.3 * sin(TAU * 50.0 * t) + 0.18 * sin(TAU * 100.0 * t) + 0.08 * sin(TAU * 150.0 * t) + 0.04 * sin(TAU * 250.0 * t))
	return wav(out, true)


## Low surf: brown noise with a slow swell envelope that loops (4 s period).
func make_sea() -> AudioStreamWAV:
	var n := RATE * 4
	var out := PackedFloat32Array()
	var lo := 0.0
	for i in n:
		lo = lo * 0.995 + (randf() * 2.0 - 1.0) * 0.05
		var env := 0.55 + 0.45 * sin(TAU * float(i) / n)
		out.append(lo * env * 1.6)
	var fade := 3000
	for i in fade:
		var a := float(i) / fade
		out[i] = out[i] * a + out[n - fade + i] * (1.0 - a)
	return wav(out.slice(0, n - fade), true)


func make_roar() -> AudioStreamWAV:
	var n := RATE * 2
	var out := PackedFloat32Array()
	var lo := 0.0
	var mid := 0.0
	for i in n:
		var w := randf() * 2.0 - 1.0
		lo += (w - lo) * 0.03
		mid += (w - mid) * 0.25
		var t := float(i) / RATE
		out.append(lo * 1.2 + (mid - lo) * 0.25 + 0.12 * sin(TAU * 120.0 * t) + 0.05 * sin(TAU * 240.0 * t))
	var fade := 2000
	for i in fade:
		var a := float(i) / fade
		out[i] = out[i] * a + out[n - fade + i] * (1.0 - a)
	return wav(out.slice(0, n - fade), true)


func make_air() -> AudioStreamWAV:
	var n := RATE * 2
	var out := PackedFloat32Array()
	var lo := 0.0
	for i in n:
		var w := randf() * 2.0 - 1.0
		lo += (w - lo) * 0.35
		out.append(lo * 0.35 + 0.03 * sin(TAU * 440.0 * float(i) / RATE))
	var fade := 2000
	for i in fade:
		var a := float(i) / fade
		out[i] = out[i] * a + out[n - fade + i] * (1.0 - a)
	return wav(out.slice(0, n - fade), true)


## On quit: stop every player and drop the generated streams, so nothing is left playing (no leaked playbacks).
func shutdown():
	_exit_tree()


func _exit_tree():
	for c in get_children():
		if c is AudioStreamPlayer:
			c.stop()
			c.stream = null
	cues.clear()
	note_cache.clear()
	beds.clear()
	chord.clear()
	voices.clear()

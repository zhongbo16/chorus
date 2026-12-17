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


func start():
	if not rain_p.playing:
		rain_p.play()
	rain_p.stream_paused = false

func suspend():
	rain_p.stream_paused = true
	hold_tone(-1.0)

func cue(name: String):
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

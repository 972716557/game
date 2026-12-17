extends SceneTree

## Generates studio-clean 44.1kHz 16-bit PCM .wav audio assets in res://assets/audio/:
## - bgm_harbor.wav (16s seamless pentatonic coastal melody)
## - bgm_underwater.wav (12s seamless deep underwater ambient swell)
## - 4 distinct, warm low-pass/band-pass filtered surface footsteps (zero white-noise static):
##     * sfx_step_stone.wav (muted rubber boot tap on cobblestone)
##     * sfx_step_wood.wav  (hollow warm cedar plank resonance on bridge/pier)
##     * sfx_step_grass.wav (soft gentle meadow brush)
##     * sfx_step_sand.wav  (soft damp coastal sand step)
## - sfx_swim_stroke.wav, sfx_dialogue_blip.wav, sfx_harpoon.wav, sfx_catch.wav

const SR := 44100

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/audio"))
	_gen_bgm_harbor()
	_gen_bgm_underwater()
	_gen_step_stone()
	_gen_step_wood()
	_gen_step_grass()
	_gen_step_sand()
	_gen_swim_stroke()
	_gen_dialogue_blip()
	_gen_harpoon()
	_gen_catch()
	_gen_rod_cast()
	_gen_bobber_plop()
	_gen_fish_bite()
	print("Generated all 44.1kHz audio assets in res://assets/audio/")
	quit(0)


func _save_wav(path: String, samples: PackedFloat32Array) -> void:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(round(clampf(samples[i], -0.98, 0.98) * 32767.0)), -32768, 32767)
		pcm[i * 2] = v & 0xFF
		pcm[i * 2 + 1] = (v >> 8) & 0xFF

	var f := FileAccess.open(path, FileAccess.WRITE)
	var data_size := pcm.size()
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + data_size)
	f.store_buffer("WAVE".to_ascii_buffer())
	f.store_buffer("fmt ".to_ascii_buffer())
	f.store_32(16) # PCM chunk size
	f.store_16(1)  # PCM format
	f.store_16(1)  # Mono
	f.store_32(SR)
	f.store_32(SR * 2)
	f.store_16(2)
	f.store_16(16)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(data_size)
	f.store_buffer(pcm)
	f.close()


func _gen_bgm_harbor() -> void:
	var dur := 16.0
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)

	var notes := [
		523.25, 659.25, 783.99, 659.25, 587.33, 659.25, 523.25, 392.00,
		440.00, 523.25, 659.25, 587.33, 523.25, 440.00, 392.00, 523.25
	]
	var bass := [130.81, 130.81, 130.81, 130.81, 196.00, 196.00, 196.00, 196.00, 174.61, 174.61, 174.61, 174.61, 196.00, 196.00, 130.81, 130.81]

	for i in range(n):
		var t := float(i) / float(SR)
		var beat := int(floor(t)) % 16
		var local_t := fmod(t, 1.0)
		var f_mel: float = notes[beat]
		var f_bas: float = bass[beat]

		var env_m := exp(-local_t * 3.8) * minf(1.0, local_t * 40.0)
		var mel := (sin(TAU * f_mel * t) * 0.7 + sin(TAU * f_mel * 2.0 * t) * 0.2) * env_m * 0.16

		var env_b := sin(PI * local_t) * 0.4 + 0.6
		var bas := sin(TAU * f_bas * t) * env_b * 0.10

		buf[i] = mel + bas
	_save_wav("res://assets/audio/bgm_harbor.wav", buf)


func _gen_bgm_underwater() -> void:
	var dur := 12.0
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SR)
		var pad := sin(TAU * 110.0 * t) * 0.10 + sin(TAU * 165.0 * t) * 0.06
		var swell := 0.65 + 0.35 * sin(TAU * (t / 6.0))
		var chime_t := fmod(t, 3.0)
		var chime := sin(TAU * 660.0 * t) * exp(-chime_t * 2.8) * minf(1.0, chime_t * 30.0) * 0.08
		buf[i] = pad * swell + chime
	_save_wav("res://assets/audio/bgm_underwater.wav", buf)


## Warm rubber boot tap on cobblestone (true phase integration + 2-pole ~820Hz low-pass, zero static hiss)
func _gen_step_stone() -> void:
	var dur := 0.075
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	var phase := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	var hp_prev := 0.0
	for i in range(n):
		var t := float(i) / float(SR)
		var freq := lerpf(132.0, 64.0, clampf(t / 0.045, 0.0, 1.0))
		phase += TAU * freq / float(SR)
		var attack := smoothstep(0.0, 0.004, t)
		var thud := sin(phase) * exp(-t * 58.0) * 0.52

		var raw := rng.randf_range(-1.0, 1.0)
		lp1 += (raw - lp1) * 0.11 # ~820 Hz cutoff @ 44.1kHz
		lp2 += (lp1 - lp2) * 0.11
		var band := lp2 - hp_prev
		hp_prev += (lp2 - hp_prev) * 0.03
		var tap := band * exp(-t * 72.0) * 0.42

		buf[i] = (thud + tap) * attack * 0.36
	_save_wav("res://assets/audio/sfx_step_stone.wav", buf)


## Hollow warm cedar plank resonance on wooden bridge / pier
func _gen_step_wood() -> void:
	var dur := 0.095
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var ph1 := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(n):
		var t := float(i) / float(SR)
		var attack := smoothstep(0.0, 0.0045, t)
		ph1 += TAU * lerpf(168.0, 142.0, clampf(t / 0.06, 0.0, 1.0)) / float(SR)
		ph2 += TAU * 286.0 / float(SR)
		ph3 += TAU * 438.0 / float(SR)

		# Hollow damped wooden plank modes
		var wood_body := (
			sin(ph1) * exp(-t * 42.0) * 0.50
			+ sin(ph2) * exp(-t * 64.0) * 0.28
			+ sin(ph3) * exp(-t * 95.0) * 0.14
		)
		var raw := rng.randf_range(-1.0, 1.0)
		lp1 += (raw - lp1) * 0.085 # ~620 Hz warm wood knock
		lp2 += (lp1 - lp2) * 0.085
		var knock := lp2 * exp(-t * 80.0) * 0.24

		buf[i] = (wood_body + knock) * attack * 0.38
	_save_wav("res://assets/audio/sfx_step_wood.wav", buf)


## Soft gentle meadow grass brush (smooth attack, band-limited soft rustle, quiet)
func _gen_step_grass() -> void:
	var dur := 0.090
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var phase := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	var hp := 0.0
	for i in range(n):
		var t := float(i) / float(SR)
		phase += TAU * lerpf(86.0, 52.0, clampf(t / 0.05, 0.0, 1.0)) / float(SR)
		var soft_thud := sin(phase) * smoothstep(0.0, 0.008, t) * exp(-t * 52.0) * 0.26

		var raw := rng.randf_range(-1.0, 1.0)
		lp1 += (raw - lp1) * 0.15 # ~1150 Hz
		lp2 += (lp1 - lp2) * 0.15
		hp += (lp2 - hp) * 0.055  # remove muddy lows from brush
		var brush_env := sin(PI * clampf(t / dur, 0.0, 1.0)) * exp(-t * 18.0)
		var brush := (lp2 - hp) * brush_env * 0.36

		buf[i] = (soft_thud + brush) * 0.30
	_save_wav("res://assets/audio/sfx_step_grass.wav", buf)


## Soft damp coastal beach sand step (gentle cushioned heel-toe roll)
func _gen_step_sand() -> void:
	var dur := 0.095
	var n := int(dur * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var phase := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	var hp := 0.0
	for i in range(n):
		var t := float(i) / float(SR)
		phase += TAU * lerpf(94.0, 56.0, clampf(t / 0.055, 0.0, 1.0)) / float(SR)
		var heel := sin(phase) * smoothstep(0.0, 0.007, t) * exp(-t * 48.0) * 0.30

		var raw := rng.randf_range(-1.0, 1.0)
		lp1 += (raw - lp1) * 0.125 # ~920 Hz warm sand grain
		lp2 += (lp1 - lp2) * 0.125
		hp += (lp2 - hp) * 0.045
		var roll_env := (exp(-pow((t - 0.016) / 0.018, 2.0)) * 0.7 + exp(-pow((t - 0.044) / 0.024, 2.0)) * 0.45)
		var grain := (lp2 - hp) * roll_env * 0.40

		buf[i] = (heel + grain) * 0.32
	_save_wav("res://assets/audio/sfx_step_sand.wav", buf)


func _gen_swim_stroke() -> void:
	var n := int(0.15 * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SR)
		var env := sin(PI * clampf(t / 0.15, 0.0, 1.0)) * exp(-t * 10.0)
		var noise := randf() * 2.0 - 1.0
		lp = lerpf(lp, noise, 0.08)
		buf[i] = lp * env * 0.40
	_save_wav("res://assets/audio/sfx_swim_stroke.wav", buf)


func _gen_dialogue_blip() -> void:
	var n := int(0.06 * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SR)
		var env := exp(-t * 42.0) * minf(1.0, t * 200.0)
		var tone := sin(TAU * 520.0 * t) * 0.7 + sin(TAU * 1040.0 * t) * 0.2
		buf[i] = tone * env * 0.30
	_save_wav("res://assets/audio/sfx_dialogue_blip.wav", buf)


func _gen_harpoon() -> void:
	var n := int(0.12 * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SR)
		var env := exp(-t * 24.0)
		phase += TAU * lerpf(420.0, 120.0, clampf(t / 0.12, 0.0, 1.0)) / float(SR)
		lp = lerpf(lp, randf() * 2.0 - 1.0, 0.18)
		buf[i] = (sin(phase) * 0.48 + lp * 0.22) * env * 0.42
	_save_wav("res://assets/audio/sfx_harpoon.wav", buf)


func _gen_catch() -> void:
	var n := int(0.28 * SR)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in range(n):
		var t := float(i) / float(SR)
		var freq := 587.33 if t < 0.11 else 880.00
		var lt := t if t < 0.11 else (t - 0.11)
		var env := exp(-lt * 14.0) * minf(1.0, lt * 120.0)
		buf[i] = (sin(TAU * freq * t) * 0.75 + sin(TAU * freq * 2.0 * t) * 0.2) * env * 0.38
	_save_wav("res://assets/audio/sfx_catch.wav", buf)


## Bamboo/wood fishing rod whip-whoosh cast sound
func _gen_rod_cast() -> void:
	var dur := 0.18
	var n := int(dur * SR)
	var buf := PackedFloat32Array(); buf.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = 707
	var lp1 := 0.0; var lp2 := 0.0; var hp := 0.0
	var ph := 0.0
	for i in range(n):
		var t := float(i) / float(SR)
		var u := clampf(t / dur, 0.0, 1.0)
		var env := sin(PI * pow(u, 0.75)) * exp(-t * 5.5)
		var cutoff := lerpf(0.06, 0.24, sin(PI * u))
		var raw := rng.randf_range(-1.0, 1.0)
		lp1 += (raw - lp1) * cutoff
		lp2 += (lp1 - lp2) * cutoff
		hp += (lp2 - hp) * 0.035
		ph += TAU * lerpf(240.0, 520.0, u) / float(SR)
		var whistle := sin(ph) * 0.16
		buf[i] = ((lp2 - hp) * 0.85 + whistle) * env * 0.42
	_save_wav("res://assets/audio/sfx_rod_cast.wav", buf)


## Crisp water droplet plop when bobber lands in open water
func _gen_bobber_plop() -> void:
	var dur := 0.14
	var n := int(dur * SR)
	var buf := PackedFloat32Array(); buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SR)
		# Classic rising bubble pitch (280Hz -> 690Hz) for authentic water plop!
		var freq := lerpf(270.0, 710.0, clampf(t / 0.065, 0.0, 1.0))
		ph += TAU * freq / float(SR)
		var plop := sin(ph) * smoothstep(0.0, 0.004, t) * exp(-t * 36.0) * 0.62
		lp = lerpf(lp, randf() * 2.0 - 1.0, 0.12)
		var splash := lp * exp(-t * 28.0) * 0.20
		buf[i] = (plop + splash) * 0.42
	_save_wav("res://assets/audio/sfx_bobber_plop.wav", buf)


## Energetic double-splash & taut line tug when a fish bites the hook!
func _gen_fish_bite() -> void:
	var dur := 0.20
	var n := int(dur * SR)
	var buf := PackedFloat32Array(); buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SR)
		var f1 := 520.0 if t < 0.075 else 780.0
		ph += TAU * f1 / float(SR)
		var lt := t if t < 0.075 else (t - 0.075)
		var ping := sin(ph) * exp(-lt * 32.0) * smoothstep(0.0, 0.003, lt) * 0.48
		lp = lerpf(lp, randf() * 2.0 - 1.0, 0.16)
		var churn := lp * sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.32
		buf[i] = (ping + churn) * 0.44
	_save_wav("res://assets/audio/sfx_fish_bite.wav", buf)

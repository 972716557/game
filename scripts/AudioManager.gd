extends Node

## Global AudioManager Autoload:
## - Seamless looping BGM ("harbor" & "underwater") with crossfade
## - 44.1kHz surface-aware filtered footsteps (step_stone, step_wood, step_grass, step_sand)
##   mixed gently below BGM (-16.0 to -18.5 dB) with subtle pitch variation
## - Swim stroke, harpoon, catch, and NPC dialogue blip SFX

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _current_bgm: String = ""
var _streams: Dictionary = {}


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMPlayer"
	_bgm_player.volume_db = -8.0
	add_child(_bgm_player)

	for i in range(6):
		var sp := AudioStreamPlayer.new()
		sp.name = "SFX_%d" % i
		add_child(sp)
		_sfx_players.append(sp)

	_streams["harbor"]     = _load_wav("res://assets/audio/bgm_harbor.wav", true)
	_streams["underwater"] = _load_wav("res://assets/audio/bgm_underwater.wav", true)
	_streams["step_stone"] = _load_wav("res://assets/audio/sfx_step_stone.wav", false)
	_streams["step_wood"]  = _load_wav("res://assets/audio/sfx_step_wood.wav", false)
	_streams["step_grass"] = _load_wav("res://assets/audio/sfx_step_grass.wav", false)
	_streams["step_sand"]  = _load_wav("res://assets/audio/sfx_step_sand.wav", false)
	_streams["step"]       = _streams["step_stone"]
	_streams["swim"]       = _load_wav("res://assets/audio/sfx_swim_stroke.wav", false)
	_streams["blip"]       = _load_wav("res://assets/audio/sfx_dialogue_blip.wav", false)
	_streams["harpoon"]    = _load_wav("res://assets/audio/sfx_harpoon.wav", false)
	_streams["catch"]      = _load_wav("res://assets/audio/sfx_catch.wav", false)
	_streams["rod_cast"]   = _load_wav("res://assets/audio/sfx_rod_cast.wav", false)
	_streams["bobber_plop"]= _load_wav("res://assets/audio/sfx_bobber_plop.wav", false)
	_streams["fish_bite"]  = _load_wav("res://assets/audio/sfx_fish_bite.wav", false)

	play_bgm("harbor")


func play_bgm(track: String) -> void:
	if _current_bgm == track or not _streams.has(track) or _streams[track] == null:
		return
	_current_bgm = track
	if _bgm_player.playing:
		var tw := create_tween()
		tw.tween_property(_bgm_player, "volume_db", -28.0, 0.30)
		tw.tween_callback(func() -> void:
			_bgm_player.stream = _streams[track]
			_bgm_player.play()
		)
		tw.tween_property(_bgm_player, "volume_db", -8.0, 0.35)
	else:
		_bgm_player.stream = _streams[track]
		_bgm_player.volume_db = -8.0
		_bgm_player.play()


func play_footstep() -> void:
	play_footstep_surface("stone")


func play_footstep_surface(surface: String = "stone") -> void:
	var key := "step_" + surface
	if not _streams.has(key) or _streams[key] == null:
		key = "step_stone"
	var vol_db := -16.0
	match surface:
		"wood":
			vol_db = -15.5
		"grass":
			vol_db = -18.5
		"sand":
			vol_db = -17.5
		_:
			vol_db = -16.2
	_play_sfx(key, randf_range(0.94, 1.07), vol_db)


func play_swim_stroke() -> void:
	_play_sfx("swim", randf_range(0.92, 1.08), -10.0)


func play_dialogue_blip(pitch: float = 1.0) -> void:
	_play_sfx("blip", pitch * randf_range(0.95, 1.06), -9.0)


func play_sfx(sfx_name: String, vol_db: float = -6.0) -> void:
	_play_sfx(sfx_name, randf_range(0.96, 1.04), vol_db)


func _play_sfx(key: String, pitch: float, vol_db: float) -> void:
	var st: AudioStream = _streams.get(key)
	if st == null or _sfx_players.is_empty():
		return
	var p := _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_players.size()
	p.stream = st
	p.pitch_scale = pitch
	p.volume_db = vol_db
	p.play()


func _load_wav(path: String, loop: bool) -> AudioStreamWAV:
	# Always prefer reading raw PCM WAV directly from disk if available so freshly generated
	# 44.1kHz WAVs take effect immediately without stale Editor .import sample-rate caches!
	var abs_path := ProjectSettings.globalize_path(path)
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		f = FileAccess.open(path, FileAccess.READ)
	if f != null:
		var bytes := f.get_buffer(f.get_length())
		f.close()
		if bytes.size() > 44:
			var channels := int(bytes.decode_u16(22))
			var sr := int(bytes.decode_u32(24))
			if sr < 8000 or sr > 96000:
				sr = 44100
			var wav := AudioStreamWAV.new()
			wav.format = AudioStreamWAV.FORMAT_16_BITS
			wav.mix_rate = sr
			wav.stereo = (channels == 2)
			var pcm := bytes.slice(44)
			wav.data = pcm
			if loop:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = pcm.size() / (4 if wav.stereo else 2)
			return wav

	if ResourceLoader.exists(path):
		var res := load(path)
		if res is AudioStreamWAV:
			if loop:
				res.loop_mode = AudioStreamWAV.LOOP_FORWARD
			return res
	return null

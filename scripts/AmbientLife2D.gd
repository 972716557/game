extends Node2D
class_name AmbientLife2D

## Living coastal atmosphere for HarborStory 2D:
## - WaterFXLayer (z_index = -5, BELOW pier & trees): animated ocean waves, caustics, beach surf, waterfall ripples
## - Sky/Foreground FX (z_index = 4, ABOVE roofs): soft feathered chimney smoke, lantern halos, seagulls, sun motes

var _time := 0.0
var _gulls: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
var _smoke_puffs: Array[Sprite2D] = []
var _water_fx: Node2D


func _ready() -> void:
	z_index = 4
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026

	# Separate WaterFX child at z_index = -5 so ripples/surf stay BELOW WalkablePierLayer (0) and WorldEntities (2)
	_water_fx = Node2D.new()
	_water_fx.name = "WaterFXLayer"
	_water_fx.z_as_relative = false
	_water_fx.z_index = -5
	_water_fx.draw.connect(_draw_water_fx)
	add_child(_water_fx)

	for i in range(18):
		_waves.append({
			"pos": Vector2(rng.randf_range(760.0, 1245.0), rng.randf_range(260.0, 695.0)),
			"len": rng.randf_range(22.0, 48.0),
			"speed": rng.randf_range(0.6, 1.25),
			"phase": rng.randf_range(0.0, TAU)
		})

	# Soft radial-feathered smoke sprites for natural wispy chimney smoke
	var smoke_tex := _make_soft_puff_tex()
	for i in range(7):
		var sp := Sprite2D.new()
		sp.texture = smoke_tex
		_smoke_puffs.append(sp)
		add_child(sp)

	for i in range(4):
		_gulls.append({
			"x": rng.randf_range(120.0, 1180.0),
			"y": rng.randf_range(38.0, 185.0),
			"speed": rng.randf_range(22.0, 38.0),
			"phase": rng.randf_range(0.0, TAU),
			"scale": rng.randf_range(0.75, 1.15)
		})

	for i in range(22):
		_motes.append({
			"base": Vector2(rng.randf_range(60.0, 1220.0), rng.randf_range(160.0, 660.0)),
			"amp": Vector2(rng.randf_range(8.0, 22.0), rng.randf_range(6.0, 16.0)),
			"speed": rng.randf_range(0.5, 1.3),
			"phase": rng.randf_range(0.0, TAU),
			"r": rng.randf_range(1.6, 3.2)
		})


func _process(delta: float) -> void:
	_time += delta
	for g in _gulls:
		g["x"] += g["speed"] * delta
		if g["x"] > 1340.0:
			g["x"] = -60.0

	# Update wispy feathered chimney smoke puffs
	var base := Vector2(332.0, 118.0)
	for i in range(_smoke_puffs.size()):
		var ph := fmod(_time * 0.28 + float(i) / float(_smoke_puffs.size()), 1.0)
		var drift_x := ph * 26.0 + sin(ph * 5.5 + float(i) * 0.9) * (4.0 + ph * 8.0)
		var drift_y := -ph * 68.0
		var sp := _smoke_puffs[i]
		sp.position = base + Vector2(drift_x, drift_y)
		var sc := 0.26 + ph * 0.56
		sp.scale = Vector2(sc, sc * 0.86)
		var a := sin(ph * PI) * 0.42 * (1.0 - ph * 0.35)
		sp.modulate = Color(0.96, 0.95, 0.92, a)

	if _water_fx != null:
		_water_fx.queue_redraw()
	queue_redraw()


func _draw_water_fx() -> void:
	# 1. Animated ocean wave glints & gentle swell ripples across the sea
	for w in _waves:
		var t: float = _time * w["speed"] + w["phase"]
		var drift_x := sin(t * 0.7) * 8.0
		var drift_y := cos(t * 0.5) * 3.0
		var alpha := (0.18 + 0.22 * (sin(t * 1.4) * 0.5 + 0.5))
		var p0: Vector2 = w["pos"] + Vector2(drift_x, drift_y)
		var hw: float = w["len"] * 0.5
		var pts := PackedVector2Array([
			p0 + Vector2(-hw, 2.0 * sin(t)),
			p0 + Vector2(0.0, -2.5 * sin(t + 1.0)),
			p0 + Vector2(hw, 2.0 * cos(t))
		])
		_water_fx.draw_polyline(pts, Color(0.86, 0.98, 0.99, alpha), 2.2, true)

	# 2. Animated shoreline surf foam lapping sandy beach (stays UNDER wooden pier!)
	var p_start := Vector2(640, 735)
	var p_end := Vector2(842, 565)
	for band in range(2):
		var wave_t := fmod(_time * 0.42 + float(band) * 0.5, 1.0)
		var shift := Vector2(-wave_t * 22.0, -wave_t * 16.0)
		var alpha := sin(wave_t * PI) * 0.62
		var pts := PackedVector2Array()
		for i in range(15):
			var u := float(i) / 14.0
			var base := p_start.lerp(p_end, u)
			var ripple := sin(u * 14.0 + _time * 2.2 + float(band) * 2.0) * 5.0
			pts.append(base + shift + Vector2(ripple, -ripple * 0.5))
		_water_fx.draw_polyline(pts, Color(0.95, 0.99, 0.98, alpha), 3.4 - wave_t * 1.2, true)

	# 3. Waterfall streaks & plunge-pool splash rings (stays BEHIND oak tree!)
	for s in range(4):
		var fall_t := fmod(_time * 1.3 + float(s) * 0.25, 1.0)
		var sx := 700.0 + float(s) * 14.0 + sin(_time * 3.0 + float(s)) * 2.0
		var sy := 105.0 + fall_t * 76.0
		_water_fx.draw_line(Vector2(sx, sy), Vector2(sx, sy + 18.0), Color(0.94, 0.99, 1.0, sin(fall_t * PI) * 0.48), 2.6)

	var center := Vector2(724, 186)
	for i in range(3):
		var phase := fmod(_time * 0.85 + float(i) * 0.33, 1.0)
		var rx := 22.0 + phase * 42.0
		var ry := 7.0 + phase * 14.0
		var alpha := (1.0 - phase) * 0.52
		_water_fx.draw_set_transform(center, 0.0, Vector2(1.0, ry / rx))
		_water_fx.draw_arc(Vector2.ZERO, rx, 0.0, TAU, 22, Color(0.94, 0.99, 1.0, alpha), 2.4)
	_water_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	_draw_lantern_halos()
	_draw_seagulls()
	_draw_sun_motes()


func _draw_lantern_halos() -> void:
	var lamps := [
		Vector2(598.0, 304.0),
		Vector2(868.0, 366.0),
		Vector2(1176.0, 456.0),
		Vector2(544.0, 62.0),
		Vector2(1016.0, 18.0)
	]
	for i in range(lamps.size()):
		var pulse := 0.16 + 0.05 * sin(_time * 2.8 + float(i) * 1.1)
		draw_circle(lamps[i], 30.0, Color(1.0, 0.78, 0.34, pulse))
		draw_circle(lamps[i], 14.0, Color(1.0, 0.90, 0.56, pulse * 1.35))


func _draw_seagulls() -> void:
	for g in _gulls:
		var x: float = g["x"]
		var y: float = g["y"] + sin(_time * 1.8 + g["phase"]) * 6.0
		var s: float = g["scale"]
		var flap := sin(_time * 5.5 + g["phase"]) * 5.5 * s
		var p_mid := Vector2(x, y)
		var p_l := Vector2(x - 11.0 * s, y - 3.0 * s + flap)
		var p_r := Vector2(x + 11.0 * s, y - 3.0 * s + flap)
		draw_polyline(PackedVector2Array([p_l, p_mid, p_r]), Color(0.97, 0.96, 0.92, 0.88), 2.2 * s, true)


func _draw_sun_motes() -> void:
	for m in _motes:
		var ph: float = _time * m["speed"] + m["phase"]
		var pos: Vector2 = m["base"] + Vector2(sin(ph) * m["amp"].x, cos(ph * 0.8) * m["amp"].y)
		var a := 0.22 + 0.18 * sin(ph * 1.7)
		draw_circle(pos, m["r"], Color(1.0, 0.93, 0.68, a))


static var _puff_tex: Texture2D = null

static func _make_soft_puff_tex() -> Texture2D:
	if _puff_tex != null:
		return _puff_tex
	var sz := 48
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var ny := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
		for x in range(sz):
			var nx := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var d := sqrt(nx * nx + ny * ny)
			var f := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, f * f * (3.0 - 2.0 * f)))
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex

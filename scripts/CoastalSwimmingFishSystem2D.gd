extends Node2D
class_name CoastalSwimmingFishSystem2D

## Living Woodcut-Gouache Underwater Swimming Fish Ecosystem (`z_index = -22`):
## - Renders directly above `WaterTileMapLayer` (`z_index = -23`) and underneath beaches, riverbanks,
##   wooden piers (`z_index = -20`), under-bridge water shadows (`z_index = -19`), and 3D bridges (`z_index = -17`)!
## - Drives biomechanical S-curve head-to-tail undulation & depth submersion via `swimming_fish_2d.gdshader`.
## - Strict `TILE_WATER` boundary steering keeps every fish naturally inside open seawater & creek channels.
## - Interactive Bobber Attraction: When the player casts a bobber into nearby water, the nearest swimming
##   fish turns, swims up to nibble & strike the bobber, and becomes the EXACT fish species caught & held aloft!

const STM := preload("res://scripts/SceneTransitionManager.gd")
const SwimShader := preload("res://shaders/swimming_fish_2d.gdshader")
const TILE_SIZE := 64

const SPECIES_SPECS := {
	"sardine":  {"catch_id": "sardine",  "scale": 0.21, "speed": 42.0, "freq": 11.5, "amp": 0.085, "depth_base": 0.20},
	"mackerel": {"catch_id": "mackerel", "scale": 0.26, "speed": 48.0, "freq": 10.2, "amp": 0.078, "depth_base": 0.24},
	"seabass":  {"catch_id": "seabass",  "scale": 0.29, "speed": 36.0, "freq":  8.6, "amp": 0.070, "depth_base": 0.30},
	"snapper":  {"catch_id": "snapper",  "scale": 0.28, "speed": 38.0, "freq":  9.0, "amp": 0.072, "depth_base": 0.18},
	"puffer":   {"catch_id": "puffer",   "scale": 0.25, "speed": 26.0, "freq":  9.8, "amp": 0.062, "depth_base": 0.22},
	"angler":   {"catch_id": "seabass",  "scale": 0.27, "speed": 28.0, "freq":  8.4, "amp": 0.068, "depth_base": 0.34}
}

var _cols: int = 0
var _rows: int = 0
var _grid: PackedByteArray
var _player_ref: Node2D = null

var _textures: Dictionary = {}
var _fish_list: Array[Dictionary] = []
var _surface_rings: Array[Dictionary] = []
var _hooked_idx: int = -1
var _time: float = 0.0


func setup(zone_id: String, cols: int, rows: int, grid: PackedByteArray, player_node: Node2D) -> void:
	_cols = cols
	_rows = rows
	_grid = grid
	_player_ref = player_node
	z_index = -22

	var theme_res := preload("res://scripts/ArtTheme.gd").get_active()
	var spaths: Dictionary = theme_res.get_swimming_fish_paths() if (theme_res != null and theme_res.has_method("get_swimming_fish_paths")) else {}
	for k in spaths.keys():
		var tex := STM.load_tex(str(spaths[k]))
		if tex != null:
			_textures[str(k)] = tex

	if _textures.is_empty():
		return

	_populate_zone_fish(zone_id)
	set_process(true)


func get_active_fish_count() -> int:
	var cnt := 0
	for f in _fish_list:
		if float(f["respawn_timer"]) <= 0.0:
			cnt += 1
	return cnt


## Called by TownZoneBuilder / Player2D when a fish is hooked & pulled out of the water!
## Consumes the attracted swimming fish (respawning it later) and returns its matching catch species id.
func claim_hooked_species_near(bobber_world: Vector2) -> String:
	var best_i := _hooked_idx
	if best_i < 0 or best_i >= _fish_list.size() or float(_fish_list[best_i]["respawn_timer"]) > 0.0:
		best_i = _find_nearest_fish(bobber_world, 280.0)

	if best_i >= 0 and best_i < _fish_list.size():
		var f: Dictionary = _fish_list[best_i]
		var sp_key := str(f["species"])
		f["respawn_timer"] = 8.5
		(f["sprite"] as Sprite2D).visible = false
		_hooked_idx = -1
		var spec: Dictionary = SPECIES_SPECS.get(sp_key, SPECIES_SPECS["mackerel"])
		return str(spec["catch_id"])
	return ""


func _populate_zone_fish(zone_id: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7719 + zone_id.hash()

	# Collect safe interior water cells (all 4 orthogonal neighbors are also TILE_WATER==0)
	var deep_cells: Array[Vector2i] = []
	var creek_cells: Array[Vector2i] = []
	for y in range(1, _rows - 1):
		for x in range(1, _cols - 1):
			if _grid[y * _cols + x] != 0:
				continue
			var ortho_water := 0
			if _grid[(y - 1) * _cols + x] == 0: ortho_water += 1
			if _grid[(y + 1) * _cols + x] == 0: ortho_water += 1
			if _grid[y * _cols + (x - 1)] == 0: ortho_water += 1
			if _grid[y * _cols + (x + 1)] == 0: ortho_water += 1
			if ortho_water == 4:
				deep_cells.append(Vector2i(x, y))
			elif ortho_water >= 3 and zone_id == "Zone1_OldMainStreet" and x >= 12 and x <= 58 and y >= 15 and y <= 22:
				creek_cells.append(Vector2i(x, y))

	if zone_id == "Zone2_FishboneHarbor" or zone_id == "Zone4_SeawallBeach":
		# Curated hotspots right around the wooden fishing piers, boatyard slipway & crescent surf so players see lively fish right away!
		var harbor_anchors := [
			{"pos": Vector2(36.2 * 64.0, 29.8 * 64.0), "species": "snapper"},
			{"pos": Vector2(37.4 * 64.0, 32.0 * 64.0), "species": "mackerel"},
			{"pos": Vector2(35.8 * 64.0, 26.8 * 64.0), "species": "sardine"},
			{"pos": Vector2(36.4 * 64.0, 27.3 * 64.0), "species": "sardine"},
			{"pos": Vector2(36.0 * 64.0, 27.7 * 64.0), "species": "sardine"},
			{"pos": Vector2(38.5 * 64.0, 35.2 * 64.0), "species": "seabass"},
			{"pos": Vector2(39.4 * 64.0, 28.4 * 64.0), "species": "puffer"},
			{"pos": Vector2(29.2 * 64.0, 29.5 * 64.0), "species": "mackerel"},
			{"pos": Vector2(28.0 * 64.0, 33.2 * 64.0), "species": "snapper"},
			{"pos": Vector2(47.8 * 64.0, 28.5 * 64.0), "species": "angler"},
			{"pos": Vector2(48.6 * 64.0, 31.8 * 64.0), "species": "seabass"},
			{"pos": Vector2(15.5 * 64.0, 31.5 * 64.0), "species": "sardine"},
			{"pos": Vector2(16.1 * 64.0, 32.0 * 64.0), "species": "sardine"},
			{"pos": Vector2(15.2 * 64.0, 32.3 * 64.0), "species": "sardine"},
			{"pos": Vector2(9.2 * 64.0,  33.0 * 64.0), "species": "snapper"},
			{"pos": Vector2(21.0 * 64.0, 34.0 * 64.0), "species": "puffer"}
		]
		for ha in harbor_anchors:
			if _is_safe_water_pos(ha["pos"]):
				_spawn_single_fish(str(ha["species"]), ha["pos"], rng)

		var extra_pool := ["sardine", "mackerel", "snapper", "seabass", "puffer", "angler"]
		for _k in range(12):
			if deep_cells.is_empty():
				break
			var dc: Vector2i = deep_cells[rng.randi() % deep_cells.size()]
			var wp := Vector2((float(dc.x) + 0.5) * 64.0, (float(dc.y) + 0.5) * 64.0)
			_spawn_single_fish(extra_pool[rng.randi() % extra_pool.size()], wp, rng)
	else:
		# Zone 1: Eastern Sea Bay + Mountain-to-Sea Creek (swimming right underneath the 3 wooden bridges!)
		var town_anchors := [
			{"pos": Vector2(35.0 * 64.0, 19.5 * 64.0), "species": "mackerel"}, # Under Central Bridge!
			{"pos": Vector2(39.5 * 64.0, 18.5 * 64.0), "species": "snapper"},  # Creek east of Central Bridge!
			{"pos": Vector2(29.0 * 64.0, 18.5 * 64.0), "species": "sardine"},
			{"pos": Vector2(29.6 * 64.0, 18.8 * 64.0), "species": "sardine"},
			{"pos": Vector2(52.0 * 64.0, 19.5 * 64.0), "species": "seabass"},  # Under East Clinic Bridge!
			{"pos": Vector2(64.5 * 64.0, 27.5 * 64.0), "species": "snapper"},  # East Sandy Sea Cove!
			{"pos": Vector2(65.5 * 64.0, 31.0 * 64.0), "species": "puffer"},
			{"pos": Vector2(64.8 * 64.0, 21.5 * 64.0), "species": "mackerel"}
		]
		for ta in town_anchors:
			if _is_safe_water_pos(ta["pos"]):
				_spawn_single_fish(str(ta["species"]), ta["pos"], rng)

		var bay_pool := ["sardine", "mackerel", "snapper", "seabass", "puffer"]
		for _b in range(10):
			if deep_cells.is_empty():
				break
			var dc2: Vector2i = deep_cells[rng.randi() % deep_cells.size()]
			var wp2 := Vector2((float(dc2.x) + 0.5) * 64.0, (float(dc2.y) + 0.5) * 64.0)
			_spawn_single_fish(bay_pool[rng.randi() % bay_pool.size()], wp2, rng)
		for _c in range(4):
			if creek_cells.is_empty():
				break
			var cc: Vector2i = creek_cells[rng.randi() % creek_cells.size()]
			var cwp := Vector2((float(cc.x) + 0.5) * 64.0, (float(cc.y) + 0.5) * 64.0)
			_spawn_single_fish("sardine" if _c % 2 == 0 else "mackerel", cwp, rng)


func _spawn_single_fish(species: String, start_pos: Vector2, rng: RandomNumberGenerator) -> void:
	if not _textures.has(species):
		return
	var spec: Dictionary = SPECIES_SPECS.get(species, SPECIES_SPECS["mackerel"])
	var sp := Sprite2D.new()
	sp.name = "SwimFish_%d_%s" % [_fish_list.size(), species]
	sp.texture = _textures[species]
	var sc := float(spec["scale"]) * rng.randf_range(0.90, 1.12)
	sp.scale = Vector2(sc, sc)
	sp.position = start_pos

	var mat := ShaderMaterial.new()
	mat.shader = SwimShader
	var ph := rng.randf_range(0.0, TAU)
	var d_base := float(spec["depth_base"])
	mat.set_shader_parameter("swim_speed", float(spec["freq"]))
	mat.set_shader_parameter("swim_amp", float(spec["amp"]))
	mat.set_shader_parameter("phase", ph)
	mat.set_shader_parameter("depth", d_base)
	sp.material = mat
	add_child(sp)

	var ang := rng.randf_range(0.0, TAU)
	sp.rotation = ang
	_fish_list.append({
		"sprite": sp,
		"mat": mat,
		"species": species,
		"home_pos": start_pos,
		"pos": start_pos,
		"angle": ang,
		"target_angle": ang,
		"base_speed": float(spec["speed"]) * rng.randf_range(0.88, 1.15),
		"cur_speed": float(spec["speed"]),
		"base_freq": float(spec["freq"]),
		"depth_base": d_base,
		"phase": ph,
		"turn_timer": rng.randf_range(1.2, 3.6),
		"dart_timer": 0.0,
		"respawn_timer": 0.0
	})


func _is_safe_water_pos(world_pos: Vector2, margin_px: float = 22.0) -> bool:
	for oy in [-margin_px, 0.0, margin_px]:
		for ox in [-margin_px, 0.0, margin_px]:
			var cx := int(floor((world_pos.x + ox) / float(TILE_SIZE)))
			var cy := int(floor((world_pos.y + oy) / float(TILE_SIZE)))
			if cx < 0 or cx >= _cols or cy < 0 or cy >= _rows:
				return false
			if _grid[cy * _cols + cx] != 0:
				return false
	return true


func _find_nearest_fish(target_pos: Vector2, max_dist: float) -> int:
	var best_i := -1
	var best_d := max_dist
	for i in range(_fish_list.size()):
		var f: Dictionary = _fish_list[i]
		if float(f["respawn_timer"]) > 0.0:
			continue
		var d := Vector2(f["pos"]).distance_to(target_pos)
		if d < best_d:
			best_d = d
			best_i = i
	return best_i


func _process(delta: float) -> void:
	_time += delta
	if _player_ref == null or not is_instance_valid(_player_ref):
		var ysort := get_parent().get_node_or_null("YSortObjects") if get_parent() != null else null
		if ysort != null:
			_player_ref = ysort.get_node_or_null("Protagonist") as Node2D

	# Check if player currently has a floating bobber in WAIT (2) or BITE (3)
	var bobber_active := false
	var bobber_biting := false
	var bobber_world := Vector2.ZERO
	if _player_ref != null and is_instance_valid(_player_ref):
		var fstate := int(_player_ref.get("_fishing_state"))
		if fstate == 2 or fstate == 3:
			bobber_active = true
			bobber_biting = (fstate == 3)
			bobber_world = _player_ref.global_position + Vector2(_player_ref.get("_bobber_local"))
			if _hooked_idx < 0 or _hooked_idx >= _fish_list.size() or float(_fish_list[_hooked_idx]["respawn_timer"]) > 0.0:
				_hooked_idx = _find_nearest_fish(bobber_world, 280.0)
		elif fstate == 0:
			_hooked_idx = -1

	for i in range(_fish_list.size()):
		var f: Dictionary = _fish_list[i]
		var sp := f["sprite"] as Sprite2D
		var mat := f["mat"] as ShaderMaterial

		if float(f["respawn_timer"]) > 0.0:
			f["respawn_timer"] = float(f["respawn_timer"]) - delta
			if float(f["respawn_timer"]) <= 0.0:
				f["pos"] = f["home_pos"]
				sp.position = f["home_pos"]
				sp.visible = true
			continue

		var pos: Vector2 = f["pos"]
		var ang := float(f["angle"])
		var base_spd := float(f["base_speed"])
		var target_spd := base_spd
		var target_freq := float(f["base_freq"])
		var depth_val := clampf(float(f["depth_base"]) + sin(_time * 0.9 + float(f["phase"])) * 0.14, 0.08, 0.72)

		if bobber_active and i == _hooked_idx:
			# Curiously swim toward the player's bobber, circle/nibble it, and strike on BITE!
			var to_bob := bobber_world - pos
			var dist := to_bob.length()
			depth_val = 0.09 # Rise right up beneath the water surface!
			if bobber_biting:
				f["target_angle"] = to_bob.angle()
				target_spd = base_spd * 1.9 if dist > 10.0 else 8.0
				target_freq = float(f["base_freq"]) * 1.85
			else:
				if dist > 26.0:
					f["target_angle"] = to_bob.angle()
					target_spd = base_spd * 1.45
					target_freq = float(f["base_freq"]) * 1.35
				else:
					# Circle tantalizingly right around the bobber!
					f["target_angle"] = to_bob.angle() + PI * 0.42
					target_spd = base_spd * 0.75
					target_freq = float(f["base_freq"]) * 1.15
		else:
			f["turn_timer"] = float(f["turn_timer"]) - delta
			if float(f["turn_timer"]) <= 0.0:
				f["turn_timer"] = randf_range(1.6, 4.2)
				var to_home := Vector2(f["home_pos"]) - pos
				if to_home.length() > 260.0:
					f["target_angle"] = to_home.angle() + randf_range(-0.45, 0.45)
				else:
					f["target_angle"] = ang + randf_range(-1.15, 1.15)
				if randf() < 0.28:
					f["dart_timer"] = 0.55

			if float(f["dart_timer"]) > 0.0:
				f["dart_timer"] = maxf(0.0, float(f["dart_timer"]) - delta)
				target_spd = base_spd * 1.75
				target_freq = float(f["base_freq"]) * 1.55

		# Steer away smoothly BEFORE touching any shoreline, pier piling, or map edge!
		var probe_pos := pos + Vector2.RIGHT.rotated(ang) * 34.0
		if not _is_safe_water_pos(probe_pos, 18.0):
			# Find clearest water escape direction
			var best_escape := ang + PI
			for step_k in range(1, 8):
				var test_a := ang + float(step_k) * (TAU / 8.0)
				if _is_safe_water_pos(pos + Vector2.RIGHT.rotated(test_a) * 38.0, 18.0):
					best_escape = test_a
					break
			ang = lerp_angle(ang, best_escape, minf(1.0, delta * 9.5))
			f["target_angle"] = best_escape
		else:
			ang = lerp_angle(ang, float(f["target_angle"]), minf(1.0, delta * 3.4))

		var cur_spd := lerpf(float(f["cur_speed"]), target_spd, minf(1.0, delta * 5.0))
		var next_pos := pos + Vector2.RIGHT.rotated(ang) * cur_spd * delta
		if _is_safe_water_pos(next_pos, 14.0):
			pos = next_pos
		else:
			ang += PI * 0.65

		f["pos"] = pos
		f["angle"] = ang
		f["cur_speed"] = cur_spd

		sp.position = pos
		sp.rotation = ang
		mat.set_shader_parameter("swim_speed", target_freq)
		mat.set_shader_parameter("depth", depth_val)

		# Occasional delicate surface water ring when a shallow fish flicks near the top
		if depth_val < 0.16 and randf() < delta * 0.55 and _surface_rings.size() < 18:
			_surface_rings.append({"pos": pos, "age": 0.0, "dur": 0.85, "max_r": randf_range(10.0, 16.0)})

	for ri in range(_surface_rings.size() - 1, -1, -1):
		_surface_rings[ri]["age"] = float(_surface_rings[ri]["age"]) + delta
		if float(_surface_rings[ri]["age"]) >= float(_surface_rings[ri]["dur"]):
			_surface_rings.remove_at(ri)

	if not _surface_rings.is_empty():
		queue_redraw()


func _draw() -> void:
	for r in _surface_rings:
		var u := clampf(float(r["age"]) / maxf(0.01, float(r["dur"])), 0.0, 1.0)
		var rad := lerpf(3.0, float(r["max_r"]), u)
		var alpha := (1.0 - u) * 0.34
		draw_set_transform(r["pos"], 0.0, Vector2(1.0, 0.55))
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 16, Color(0.90, 0.98, 0.97, alpha), 1.3)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

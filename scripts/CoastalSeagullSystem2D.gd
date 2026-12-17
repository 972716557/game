extends Node2D
class_name CoastalSeagullSystem2D

## Living Woodcut-Ink & Matte-Gouache Coastal Seagull Ecosystem:
## Replaces the old 3-point white V-polyline cursor shapes with genuine hand-painted seagulls:
## 1. Perched Waterfront Gulls (Y-sorted on pier bollards, dockside barrels, bridge posts & coastal rocks):
##    - Idle breathing, curious head-pecks, and natural left/right sea-watching turns.
##    - Startle Takeoff: When the player or Black Shiba approaches within 74px, the gull launches into
##      multi-frame wingbeat flight, climbs out over the bay, wheels for ~9s, and glides back to perch!
## 2. Soaring Coastal Thermal Gulls (Overhead z_index=20):
##    - Wheel in smooth elliptical coastal arcs strictly over sea bays, estuaries, beaches & harbor piers.
##    - Authentic flap-and-glide cadence (3 crisp wingbeats -> serene outstretched M-wing thermal glide)
##      with banking tilt and soft offset water/ground shadows below!

const STM := preload("res://scripts/SceneTransitionManager.gd")

enum PerchState { PERCHED = 0, TAKEOFF = 1, CIRCLING = 2, LANDING = 3 }

var _fly_frames: Array[Texture2D] = []
var _perch_tex: Texture2D = null
var _shadow_tex: Texture2D = null

var _player_ref: Node2D = null
var _shiba_ref: Node2D = null
var _ysort_ref: Node2D = null

var _soaring_gulls: Array[Dictionary] = []
var _perched_gulls: Array[Dictionary] = []
var _time: float = 0.0


func setup(zone_id: String, world_w: float, world_h: float, ysort_node: Node2D, player_node: Node2D, shiba_node: Node2D, shadow_tex: Texture2D) -> void:
	_ysort_ref = ysort_node
	_player_ref = player_node
	_shiba_ref = shiba_node
	_shadow_tex = shadow_tex
	z_index = 20

	var theme_res := preload("res://scripts/ArtTheme.gd").get_active()
	var gpaths: Dictionary = theme_res.get_seagull_sprite_paths() if (theme_res != null and theme_res.has_method("get_seagull_sprite_paths")) else {}
	var t_up := STM.load_tex(str(gpaths.get("fly_up", "")))
	var t_glide := STM.load_tex(str(gpaths.get("fly_glide", "")))
	var t_down := STM.load_tex(str(gpaths.get("fly_down", "")))
	_perch_tex = STM.load_tex(str(gpaths.get("perch", "")))

	if t_up != null and t_glide != null and t_down != null:
		_fly_frames = [t_up, t_glide, t_down, t_glide]

	if _fly_frames.is_empty() or _perch_tex == null:
		return

	_spawn_soaring_flock(zone_id, world_w, world_h)
	_spawn_perched_gulls(zone_id)


func _spawn_soaring_flock(zone_id: String, world_w: float, world_h: float) -> void:
	# Curated coastal flight orbits centered over seawater, estuaries, beaches & piers (never stuck inland!)
	var orbits: Array = []
	if zone_id == "Zone2_FishboneHarbor" or zone_id == "Zone4_SeawallBeach":
		orbits = [
			{"cx": 36.5 * 64.0, "cy": 24.5 * 64.0, "rx": 340.0, "ry": 165.0, "spd": 0.24, "ph": 1.35, "sc": 0.33},
			{"cx": 46.5 * 64.0, "cy": 25.5 * 64.0, "rx": 360.0, "ry": 185.0, "spd": -0.21, "ph": 1.9, "sc": 0.34},
			{"cx": 16.5 * 64.0, "cy": 27.5 * 64.0, "rx": 380.0, "ry": 175.0, "spd": 0.22, "ph": 3.5, "sc": 0.31},
			{"cx": 29.5 * 64.0, "cy": 31.5 * 64.0, "rx": 330.0, "ry": 160.0, "spd": -0.26, "ph": 4.8, "sc": 0.32},
			{"cx": 53.0 * 64.0, "cy": 18.5 * 64.0, "rx": 310.0, "ry": 150.0, "spd": 0.23, "ph": 2.7, "sc": 0.30}
		]
	else:
		# Zone 1: Eastern Sea Bay, Sandy Cove, Mountain-to-Sea Creek Estuary & Central River Bridge
		orbits = [
			{"cx": 61.5 * 64.0, "cy": 22.0 * 64.0, "rx": 320.0, "ry": 260.0, "spd": 0.22, "ph": 0.4, "sc": 0.33},
			{"cx": 62.0 * 64.0, "cy": 33.0 * 64.0, "rx": 290.0, "ry": 220.0, "spd": -0.24, "ph": 2.3, "sc": 0.31},
			{"cx": 36.5 * 64.0, "cy": 18.8 * 64.0, "rx": 360.0, "ry": 115.0, "spd": 0.25, "ph": 1.4, "sc": 0.30},
			{"cx": 54.0 * 64.0, "cy": 18.5 * 64.0, "rx": 310.0, "ry": 140.0, "spd": -0.21, "ph": 4.1, "sc": 0.32}
		]

	for i in range(orbits.size()):
		var ob: Dictionary = orbits[i]
		var sh := Sprite2D.new()
		sh.name = "SoarShadow_%d" % i
		sh.texture = _shadow_tex
		sh.modulate = Color(0.05, 0.11, 0.13, 0.22)
		sh.scale = Vector2(0.30, 0.20)
		add_child(sh)

		var sp := Sprite2D.new()
		sp.name = "SoarGull_%d" % i
		sp.texture = _fly_frames[1]
		var s: float = float(ob["sc"])
		sp.scale = Vector2(s, s)
		add_child(sp)

		_soaring_gulls.append({
			"sprite": sp,
			"shadow": sh,
			"cx": clampf(float(ob["cx"]), 180.0, world_w - 180.0),
			"cy": clampf(float(ob["cy"]), 160.0, world_h - 180.0),
			"rx": float(ob["rx"]),
			"ry": float(ob["ry"]),
			"spd": float(ob["spd"]),
			"angle": float(ob["ph"]),
			"base_scale": s,
			"cycle_offset": float(i) * 1.37
		})


func _spawn_perched_gulls(zone_id: String) -> void:
	if _ysort_ref == null:
		return

	var perches: Array = []
	if zone_id == "Zone2_FishboneHarbor" or zone_id == "Zone4_SeawallBeach":
		perches = [
			{"pos": Vector2(36.5 * 64.0, 20.1 * 64.0), "flip": false}, # Wharf oak barrels near Fishbone Arch
			{"pos": Vector2(34.7 * 64.0, 27.6 * 64.0), "flip": false}, # Central fishing pier edge bollard
			{"pos": Vector2(45.6 * 64.0, 27.2 * 64.0), "flip": true},  # Anglerfish market east pier edge
			{"pos": Vector2(23.5 * 64.0, 26.0 * 64.0), "flip": false}, # Crescent beach coastal boulder
			{"pos": Vector2(48.3 * 64.0, 19.9 * 64.0), "flip": true}   # Tidal wooden bridge post
		]
	else:
		perches = [
			{"pos": Vector2(37.5 * 64.0, 17.0 * 64.0), "flip": true},  # Central Town-Hall Bridgehead oak barrel!
			{"pos": Vector2(21.5 * 64.0, 17.0 * 64.0), "flip": false}, # West Bridgehead oak barrel
			{"pos": Vector2(57.8 * 64.0, 23.7 * 64.0), "flip": false}, # East Sea Cove boulder
			{"pos": Vector2(58.5 * 64.0, 13.0 * 64.0), "flip": true}   # Clinic Sea-Overlook rock
		]

	for pi in range(perches.size()):
		var pc: Dictionary = perches[pi]
		var holder := Node2D.new()
		holder.name = "PerchedSeagull_%d" % pi
		holder.position = pc["pos"]
		_ysort_ref.add_child(holder)

		var sh := Sprite2D.new()
		sh.texture = _shadow_tex
		sh.scale = Vector2(0.16, 0.11)
		sh.position = Vector2(0.0, -1.0)
		sh.modulate = Color(0.10, 0.10, 0.08, 0.30)
		sh.z_index = -1
		holder.add_child(sh)

		var sp := Sprite2D.new()
		sp.name = "GullSprite"
		sp.texture = _perch_tex
		# 160x160 canvas with webbed feet at y=148 -> offset.y = -68 places feet right at (0,0)!
		sp.offset = Vector2(0.0, -68.0)
		var p_scale := 0.25
		sp.scale = Vector2(p_scale, p_scale)
		sp.flip_h = bool(pc["flip"])
		holder.add_child(sp)

		_perched_gulls.append({
			"holder": holder,
			"sprite": sp,
			"shadow": sh,
			"home_pos": Vector2(pc["pos"]),
			"home_flip": bool(pc["flip"]),
			"state": PerchState.PERCHED,
			"timer": randf_range(1.8, 4.5),
			"peck_timer": 0.0,
			"flight_t": 0.0,
			"base_scale": p_scale,
			"phase": float(pi) * 1.61
		})


func get_active_seagull_count() -> int:
	return _soaring_gulls.size() + _perched_gulls.size()


func _process(delta: float) -> void:
	_time += delta
	if _fly_frames.is_empty():
		return

	_update_soaring_flock(delta)
	_update_perched_gulls(delta)


func _update_soaring_flock(delta: float) -> void:
	for g in _soaring_gulls:
		g["angle"] = float(g["angle"]) + float(g["spd"]) * delta
		var ang := float(g["angle"])
		var rx := float(g["rx"])
		var ry := float(g["ry"])
		var spd := float(g["spd"])

		# Smooth elliptical + subtle figure-8 coastal thermal drift
		var pos := Vector2(
			float(g["cx"]) + cos(ang) * rx,
			float(g["cy"]) + sin(ang) * ry + sin(ang * 2.0) * 24.0
		)
		var vel := Vector2(
			-sin(ang) * rx * spd,
			(cos(ang) * ry + cos(ang * 2.0) * 48.0) * spd
		)

		var sp := g["sprite"] as Sprite2D
		var sh := g["shadow"] as Sprite2D
		var bsc := float(g["base_scale"])

		# Flap-and-glide cadence: 1.5s of 3 smooth wingbeats -> 2.1s of outstretched thermal glide!
		var cyc := fmod(_time + float(g["cycle_offset"]), 3.6)
		var alt_wave := sin(_time * 1.3 + float(g["cycle_offset"])) * 7.0
		if cyc < 1.45:
			var fidx := int(cyc * 8.2) % _fly_frames.size()
			sp.texture = _fly_frames[fidx]
		else:
			sp.texture = _fly_frames[1] # Outstretched M-wing thermal glide

		var facing_left := vel.x < -1.0
		sp.flip_h = facing_left
		# Gentle aerodynamic bank tilt aligned with turn curvature & vertical climb/descent
		var pitch := clampf(vel.y / maxf(20.0, absf(vel.x)), -0.30, 0.30)
		sp.rotation = (-pitch if facing_left else pitch) * 0.55
		var alt_scale := bsc * (1.0 + alt_wave * 0.004)
		sp.scale = Vector2(alt_scale, alt_scale)
		sp.position = pos + Vector2(0.0, -alt_wave)

		# Soft water/ground shadow projected 76px below-left
		sh.position = pos + Vector2(-14.0, 74.0 + alt_wave * 0.6)


func _update_perched_gulls(delta: float) -> void:
	for pg in _perched_gulls:
		var sp := pg["sprite"] as Sprite2D
		var sh := pg["shadow"] as Sprite2D
		var home: Vector2 = pg["home_pos"]
		var st: int = int(pg["state"])
		var bsc := float(pg["base_scale"])

		match st:
			PerchState.PERCHED:
				sp.texture = _perch_tex
				sp.offset = Vector2(0.0, -68.0)
				sp.z_index = 0

				# Check if player or Black Shiba runs close enough to startle the gull into takeoff!
				var startled := false
				if _player_ref != null and _player_ref.global_position.distance_to(home) < 72.0:
					startled = true
				elif _shiba_ref != null and _shiba_ref.global_position.distance_to(home) < 62.0:
					startled = true

				if startled:
					pg["state"] = PerchState.TAKEOFF
					pg["flight_t"] = 0.0
					var away_x := 1.0
					if _player_ref != null:
						away_x = -1.0 if (_player_ref.global_position.x > home.x) else 1.0
					pg["away_x"] = away_x
					sp.flip_h = (away_x < 0.0)
					continue

				# Cute idle head-peck / look-around behavior
				pg["timer"] = float(pg["timer"]) - delta
				if float(pg["timer"]) <= 0.0:
					pg["timer"] = randf_range(2.6, 5.4)
					if randf() < 0.65:
						pg["peck_timer"] = 0.28
					else:
						sp.flip_h = not sp.flip_h

				if float(pg["peck_timer"]) > 0.0:
					pg["peck_timer"] = maxf(0.0, float(pg["peck_timer"]) - delta)
					var peck := sin((0.28 - float(pg["peck_timer"])) / 0.28 * PI)
					sp.rotation = (-0.20 if sp.flip_h else 0.20) * peck
					sp.position = Vector2(0.0, -peck * 2.2)
					sp.scale = Vector2(bsc, bsc)
				else:
					sp.rotation = 0.0
					sp.position = Vector2.ZERO
					var br := 1.0 + sin(_time * 2.8 + float(pg["phase"])) * 0.018
					sp.scale = Vector2(bsc / sqrt(br), bsc * br)

				sh.position = Vector2(0.0, -1.0)
				sh.scale = Vector2(0.16, 0.11)
				sh.modulate.a = 0.30

			PerchState.TAKEOFF:
				pg["flight_t"] = float(pg["flight_t"]) + delta
				var u := clampf(float(pg["flight_t"]) / 1.15, 0.0, 1.0)
				var away_x := float(pg.get("away_x", 1.0))
				sp.z_index = 18
				sp.offset = Vector2.ZERO
				sp.texture = _fly_frames[int(float(pg["flight_t"]) * 12.5) % _fly_frames.size()]
				var fly_off := Vector2(away_x * ease(u, 1.4) * 115.0, -ease(u, 0.7) * 92.0)
				sp.position = fly_off
				sp.rotation = (-0.18 if away_x < 0.0 else 0.18) * (1.0 - u * 0.5)
				sp.scale = Vector2(bsc * 1.10, bsc * 1.10)
				sh.position = Vector2(fly_off.x - 8.0 * u, -1.0 + u * 8.0)
				sh.modulate.a = lerpf(0.30, 0.16, u)
				if u >= 1.0:
					pg["state"] = PerchState.CIRCLING
					pg["flight_t"] = 0.0

			PerchState.CIRCLING:
				pg["flight_t"] = float(pg["flight_t"]) + delta
				var ct := float(pg["flight_t"])
				var away_x := float(pg.get("away_x", 1.0))
				sp.z_index = 18
				sp.offset = Vector2.ZERO
				var cyc := fmod(ct, 2.4)
				sp.texture = _fly_frames[int(ct * 8.0) % _fly_frames.size()] if cyc < 1.0 else _fly_frames[1]
				var loop_ang := ct * 1.15
				var loop_pos := Vector2(away_x * 115.0 + sin(loop_ang) * 68.0 * away_x, -92.0 - sin(loop_ang * 0.5) * 18.0)
				var vx := cos(loop_ang) * away_x
				sp.flip_h = vx < 0.0
				sp.position = loop_pos
				sp.rotation = 0.0
				sh.position = Vector2(loop_pos.x - 10.0, 8.0)
				# Return to perch after ~7.5s once player & Shiba have walked away
				var coast_clear := (_player_ref == null or _player_ref.global_position.distance_to(home) > 105.0)
				if ct > 7.5 and coast_clear:
					pg["state"] = PerchState.LANDING
					pg["land_from"] = loop_pos
					pg["flight_t"] = 0.0

			PerchState.LANDING:
				pg["flight_t"] = float(pg["flight_t"]) + delta
				var lu := clampf(float(pg["flight_t"]) / 1.10, 0.0, 1.0)
				var from_p: Vector2 = pg.get("land_from", Vector2(80.0, -90.0))
				sp.z_index = 18 if lu < 0.85 else 0
				sp.offset = Vector2.ZERO.lerp(Vector2(0.0, -68.0), lu)
				sp.texture = _fly_frames[int(float(pg["flight_t"]) * 10.0) % _fly_frames.size()] if lu < 0.88 else _perch_tex
				var cur_p := from_p.lerp(Vector2.ZERO, ease(lu, -1.6))
				sp.flip_h = (from_p.x > 0.0) if lu < 0.9 else bool(pg["home_flip"])
				sp.position = cur_p
				sp.rotation = 0.0
				sp.scale = Vector2(bsc, bsc)
				sh.position = Vector2(cur_p.x * (1.0 - lu), -1.0)
				sh.modulate.a = lerpf(0.16, 0.30, lu)
				if lu >= 1.0:
					pg["state"] = PerchState.PERCHED
					pg["timer"] = randf_range(2.5, 4.5)

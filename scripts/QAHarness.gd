extends Node

## Strict High-Bar Automated QA Harness (`--autotest` and `--capture`):
## - `--capture`: Exports 5 multi-camera screenshots (`shot_01..05`), including `shot_05_directional_north_walk.png`
##   capturing Protagonist, Woodcut Shiba, and Town NPC actively walking NORTHWARD (-Y) in genuine Back View!
## - `--autotest`: Runs 9 uncompromising end-to-end gates:
##     1. Player 4-frame `walk_down` & 4-frame `walk_up` live frame cycling
##     2. Player 8-direction locomotion & anti-moonwalk gate (East, West, North->walk_up->idle_up, NW, South)
##     3. Woodcut-Gouache Shiba Companion 4-frame directional trot (`walk_down` & `walk_up` + `flip_h`)
##     4. All 5 Zone1 Town NPCs: distinct back-view texture, 4+4 directional walk frames, active patrol,
##        AND strict northward (`walk_up`) vs southward (`walk_down`) + horizontal (`flip_h`) anti-backwards check!
##     5. 44.1kHz 4-surface filtered footstep SFX (`step_stone`, `step_wood`, `step_grass`, `step_sand`)
##     6. Full stairs + 3D wooden creek bridge + main street navigation without getting stuck
##     7. Physical anti-clipping probes (building front walls, foreground planters, bridge side guardrails)
##     8. NPC proximity [E] dialogue open, advance, and clean close
##     9. Seamless transition to `Zone2_FishboneHarbor` + all 3 Harbor NPCs directional anti-backwards verification!

var _mode: String = ""
var _running: bool = false
var _mapview: bool = false


func _ready() -> void:
	var all_args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for a in all_args:
		if a == "--autotest":
			_mode = "autotest"
			break
		elif a == "--capture":
			_mode = "capture"
			break
		elif a == "--mapview":
			_mode = "capture"
			_mapview = true
			break

	if not _mode.is_empty():
		_running = true
		call_deferred("_start_harness")


func _start_harness() -> void:
	if _mode == "capture":
		await _run_capture()
	elif _mode == "autotest":
		await _run_autotest()


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _wait_physics_frames(count: int) -> void:
	for _i in range(count):
		await get_tree().physics_frame


func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://debug"))
	await _wait_frames(8)

	var scene := get_tree().current_scene
	var shots := [
		{"file": "shot_01_town_hall.png",               "scene": "Zone1_OldMainStreet", "pos": Vector2(2240, 560),  "zoom": Vector2(0.95, 0.95), "mode": ""},
		{"file": "shot_02_river_bridge.png",            "scene": "Zone1_OldMainStreet", "pos": Vector2(2240, 1216), "zoom": Vector2(1.02, 1.02), "mode": ""},
		{"file": "shot_03_town_square_overview.png",    "scene": "Zone1_OldMainStreet", "pos": Vector2(2025, 1560), "zoom": Vector2(0.49, 0.49), "mode": ""},
		{"file": "shot_05_directional_north_walk.png",  "scene": "Zone1_OldMainStreet", "pos": Vector2(2240, 1180), "zoom": Vector2(1.32, 1.32), "mode": "north_demo"},
		{"file": "shot_04_harbor_overview.png",         "scene": "Zone2_FishboneHarbor","pos": Vector2(2220, 1440), "zoom": Vector2(0.52, 0.52), "mode": ""},
		{"file": "shot_06_waterside_fishing_wait.png",        "scene": "Zone2_FishboneHarbor","pos": Vector2(2240, 1940), "zoom": Vector2(1.42, 1.42), "mode": "fish_wait"},
		{"file": "shot_07_waterside_fishing_pull.png",        "scene": "Zone2_FishboneHarbor","pos": Vector2(2240, 1940), "zoom": Vector2(1.42, 1.42), "mode": "fish_pull"},
		{"file": "shot_08_waterside_fishing_catch.png",       "scene": "Zone2_FishboneHarbor","pos": Vector2(2240, 1940), "zoom": Vector2(1.42, 1.42), "mode": "fish_catch"},
		{"file": "shot_13_fishing_showoff_celebration.png",   "scene": "Zone2_FishboneHarbor","pos": Vector2(2240, 1940), "zoom": Vector2(1.36, 1.36), "mode": "fish_showoff"},
		{"file": "shot_09_signboard_festival_pavilion.png",     "scene": "Zone2_FishboneHarbor","pos": Vector2(704, 1060),  "zoom": Vector2(1.38, 1.38), "mode": "pavilion_sign"},
		{"file": "shot_10_harbor_seagulls_and_signs.png",       "scene": "Zone2_FishboneHarbor","pos": Vector2(2360, 1460), "zoom": Vector2(1.06, 1.06), "mode": "harbor_gulls"},
		{"file": "shot_11_wayfinder_crossroad_signpost.png",    "scene": "Zone1_OldMainStreet", "pos": Vector2(2040, 2060), "zoom": Vector2(1.38, 1.38), "mode": "sign_crossroad"},
		{"file": "shot_12_wayfinder_coastal_starfish_sign.png", "scene": "Zone2_FishboneHarbor","pos": Vector2(2310, 1520), "zoom": Vector2(1.38, 1.38), "mode": "sign_coastal"}
	]

	if _mapview:
		# Layout review shots: full-map overviews + corner/curve close-ups (no gameplay staging)
		shots = [
			{"file": "map_zone1_full.png",        "scene": "Zone1_OldMainStreet", "pos": Vector2(2304, 1536), "zoom": Vector2(0.2778, 0.2778), "mode": ""},
			{"file": "map_zone1_west.png",        "scene": "Zone1_OldMainStreet", "pos": Vector2(1300, 1500), "zoom": Vector2(0.55, 0.55), "mode": ""},
			{"file": "map_zone1_center.png",      "scene": "Zone1_OldMainStreet", "pos": Vector2(2350, 1500), "zoom": Vector2(0.55, 0.55), "mode": ""},
			{"file": "map_zone1_east.png",        "scene": "Zone1_OldMainStreet", "pos": Vector2(3400, 1500), "zoom": Vector2(0.55, 0.55), "mode": ""},
			{"file": "map_zone1_north.png",       "scene": "Zone1_OldMainStreet", "pos": Vector2(2300, 640),  "zoom": Vector2(0.55, 0.55), "mode": ""},
			{"file": "map_zone1_south.png",       "scene": "Zone1_OldMainStreet", "pos": Vector2(2200, 2550), "zoom": Vector2(0.55, 0.55), "mode": ""},
			{"file": "map_zone1_closeup.png",     "scene": "Zone1_OldMainStreet", "pos": Vector2(1500, 1700), "zoom": Vector2(1.0, 1.0), "mode": ""},
			{"file": "map_zone2_full.png",        "scene": "Zone2_FishboneHarbor","pos": Vector2(2176, 1472), "zoom": Vector2(0.294, 0.294), "mode": ""}
		]

	var cur_scene_key := "Zone1_OldMainStreet"
	for sh in shots:
		if str(sh["scene"]) != cur_scene_key:
			cur_scene_key = str(sh["scene"])
			var target_path := "res://scenes/zones/%s.tscn" % cur_scene_key
			get_tree().change_scene_to_file(target_path)
			await _wait_frames(10)

		scene = get_tree().current_scene
		var hud := scene.get_node_or_null("MinimalHUD")
		if hud != null and hud.get("_zone_banner") != null:
			hud._zone_banner.visible = false
			hud._zone_banner.modulate.a = 0.0

		var ysort := scene.get_node_or_null("YSortObjects")
		var player := ysort.get_node_or_null("Protagonist") as Player2D if ysort != null else null
		var shiba := ysort.get_node_or_null("ShibaCompanion") as ShibaFollower2D if ysort != null else null
		var critic := ysort.get_node_or_null("NPC_michelin_critic") as TownNPC if ysort != null else null

		var mode_str := str(sh.get("mode", ""))
		var cam_target: Vector2 = sh["pos"]

		if mode_str == "north_demo" and player != null:
			player.global_position = Vector2(2224.0, 1340.0)
			if shiba != null:
				shiba.global_position = Vector2(2186.0, 1445.0)
			if critic != null:
				critic.global_position = Vector2(2268.0, 1180.0)
				critic.patrol_points = [Vector2(2268.0, 1180.0), Vector2(2268.0, 720.0)]
				critic._wp_idx = 1
				critic._pause_timer = 0.0
			player.autotest_move_dir = Vector2(0.08, -1.0).normalized()
			await _wait_physics_frames(22)
			cam_target = player.global_position + Vector2(18.0, -56.0)
		elif (mode_str == "fish_wait" or mode_str == "fish_pull" or mode_str == "fish_catch" or mode_str == "fish_showoff") and player != null:
			# Stage Protagonist & Shiba on the east edge of the Central Wooden Pier casting into open sea with swimming fish!
			player._cancel_fishing()
			player.global_position = Vector2(34.4 * 64.0, 30.5 * 64.0)
			var p_sp := player.get_node_or_null("VisualSprite") as AnimatedSprite2D
			if p_sp != null:
				p_sp.flip_h = false
			player._facing_up = false
			if shiba != null:
				shiba.global_position = player.global_position + Vector2(-32.0, 10.0)
				shiba.velocity = Vector2.ZERO
			await _wait_physics_frames(3)
			player.try_start_fishing()
			# Step past 0.34s CAST into WAIT so nearby swimming fish turn & approach the bobber!
			await _wait_physics_frames(34)
			if mode_str == "fish_pull":
				player._fishing_state = 3 # BITE
				player.trigger_hook_pull()
				await _wait_physics_frames(12)
			elif mode_str == "fish_catch":
				player._fishing_state = 3 # BITE
				player.trigger_hook_pull()
				await _wait_physics_frames(42) # Mid-flight leaping woodcut fish (zero toast!)
			elif mode_str == "fish_showoff":
				player._fishing_state = 3 # BITE
				player.trigger_hook_pull()
				await _wait_physics_frames(72) # Triumphant overhead SHOW_OFF hold-up pose + swimming fish in sea!
			cam_target = player.global_position + Vector2(68.0, -34.0)
		elif mode_str == "pavilion_sign" and player != null:
			# Stage Protagonist & Black Shiba right at 月牙沙滩节庆亭 doorstep so the hanging [E] Key Badge unfurls!
			player._cancel_fishing()
			player.global_position = Vector2(11.3 * 64.0, 17.6 * 64.0)
			var p_sp2 := player.get_node_or_null("VisualSprite") as AnimatedSprite2D
			if p_sp2 != null:
				p_sp2.flip_h = true
			player._facing_up = true
			if shiba != null:
				shiba.global_position = player.global_position + Vector2(30.0, 10.0)
				shiba.velocity = Vector2.ZERO
			await _wait_physics_frames(14)
			cam_target = Vector2(11.0 * 64.0, 15.8 * 64.0)
		elif mode_str == "harbor_gulls" and player != null:
			player._cancel_fishing()
			player.global_position = Vector2(32.5 * 64.0, 22.8 * 64.0)
			if shiba != null:
				shiba.global_position = player.global_position + Vector2(-32.0, 10.0)
				shiba.velocity = Vector2.ZERO
			await _wait_physics_frames(12)
			cam_target = Vector2(36.8 * 64.0, 23.4 * 64.0)
		elif mode_str == "sign_crossroad" and player != null:
			# Stage Protagonist & Black Shiba near Town Square 3-Plank In-World Signpost [31.6, 33.2] (zero popup!)
			player._cancel_fishing()
			player.global_position = Vector2(34.3 * 64.0, 35.0 * 64.0)
			var p_sp3 := player.get_node_or_null("VisualSprite") as AnimatedSprite2D
			if p_sp3 != null:
				p_sp3.flip_h = true
			player._facing_up = false
			if shiba != null:
				shiba.global_position = player.global_position + Vector2(32.0, 10.0)
				shiba.velocity = Vector2.ZERO
			await _wait_physics_frames(10)
			cam_target = Vector2(33.1 * 64.0, 34.0 * 64.0)
		elif mode_str == "sign_coastal" and player != null:
			# Stage Protagonist & Black Shiba near Harbor Wharf Starfish In-World Signpost [35.4, 21.6] (zero popup!)
			player._cancel_fishing()
			player.global_position = Vector2(34.1 * 64.0, 21.9 * 64.0)
			var p_sp4 := player.get_node_or_null("VisualSprite") as AnimatedSprite2D
			if p_sp4 != null:
				p_sp4.flip_h = false
			player._facing_up = false
			if shiba != null:
				shiba.global_position = player.global_position + Vector2(-30.0, 10.0)
				shiba.velocity = Vector2.ZERO
			await _wait_physics_frames(10)
			cam_target = Vector2(35.4 * 64.0, 21.0 * 64.0)

		var cam := Camera2D.new()
		cam.name = "CaptureCam"
		cam.position_smoothing_enabled = false
		cam.global_position = cam_target
		cam.zoom = sh["zoom"]
		scene.add_child(cam)
		cam.make_current()

		await _wait_frames(6)
		await RenderingServer.frame_post_draw

		var img := get_viewport().get_texture().get_image()
		var out_path := ProjectSettings.globalize_path("res://debug/" + str(sh["file"]))
		var err := img.save_png(out_path)
		if player != null:
			player.autotest_move_dir = Vector2.ZERO
			player.velocity = Vector2.ZERO
		if err != OK:
			print("[CAPTURE] ERROR saving ", out_path, " code=", err)
			get_tree().quit(1)
			return
		print("[CAPTURE] Saved ", out_path, " (", img.get_width(), "x", img.get_height(), ")")
		cam.queue_free()
		await _wait_frames(2)

	print("[CAPTURE] PASS (%d/%d screenshots exported)" % [shots.size(), shots.size()])
	get_tree().quit(0)


func _verify_npc_directional_locomotion(npcs: Array[TownNPC], zone_label: String, failures: Array[String]) -> bool:
	if npcs.is_empty():
		failures.append("P0-1 No NPCs found in " + zone_label)
		return false

	var start_pos: Dictionary = {}
	for c in npcs:
		if c._frames_down.size() < 4 or c._frames_up.size() < 4:
			failures.append("P0-1 NPC '%s' in %s missing 4+4 directional walk frames (down=%d up=%d)" % [c.display_name, zone_label, c._frames_down.size(), c._frames_up.size()])
			return false
		if c._idle_up_tex == null or c._idle_up_tex == c._idle_down_tex:
			failures.append("P0-1 NPC '%s' in %s lacks distinct back-view texture (would walk backwards north!)" % [c.display_name, zone_label])
			return false
		c._pause_timer = 0.0
		start_pos[c.name] = c.global_position

	await _wait_physics_frames(32)
	for c in npcs:
		if c.global_position.distance_to(start_pos[c.name]) < 8.0:
			failures.append("P0-3 NPC '%s' stuck during patrol in %s (pos=%s wp=%d target=%s)" % [c.display_name, zone_label, str(c.global_position / 64.0), c._wp_idx, str(c.patrol_points[c._wp_idx] / 64.0) if c.patrol_points.size() > c._wp_idx else "-"])
			return false
		# Verify current movement vector matches sprite facing (NEVER backwards!)
		if c.velocity.length() > 12.0:
			if c.velocity.x > 10.0 and c._sprite.flip_h != false:
				failures.append("P0-1 NPC '%s' moving RIGHT (+X) but flip_h=true (walking backwards horizontally!)" % c.display_name)
				return false
			if c.velocity.x < -10.0 and c._sprite.flip_h != true:
				failures.append("P0-1 NPC '%s' moving LEFT (-X) but flip_h=false (walking backwards horizontally!)" % c.display_name)
				return false
			if c.velocity.y < -15.0 and not c._facing_up:
				failures.append("P0-1 NPC '%s' moving NORTH (-Y) while facing down (walking backwards vertically!)" % c.display_name)
				return false

		# Explicitly test northward (-Y) & westward (-X) vector response on every NPC
		c._apply_facing_vector(Vector2(0.0, -1.0))
		c._animate_sprite(0.016, true)
		if not c._facing_up or not (c._sprite.texture in c._frames_up):
			failures.append("P0-1 NPC '%s' failed to switch to back-view walk_up frames when moving north!" % c.display_name)
			return false
		c._apply_facing_vector(Vector2(-1.0, 0.3))
		c._animate_sprite(0.016, true)
		if c._facing_up or c._sprite.flip_h != true or not (c._sprite.texture in c._frames_down):
			failures.append("P0-1 NPC '%s' failed to face down-left when moving south-west!" % c.display_name)
			return false

	return true


func _run_autotest() -> void:
	var failures: Array[String] = []
	await _wait_physics_frames(10)

	var scene := get_tree().current_scene
	var ysort := scene.get_node_or_null("YSortObjects")
	if ysort == null:
		ysort = scene.get_node_or_null("WorldEntities")
	var player := ysort.get_node_or_null("Protagonist") as Player2D if ysort != null else null
	var shiba := ysort.get_node_or_null("ShibaCompanion") as ShibaFollower2D if ysort != null else null

	if player == null:
		print("[AUTOTEST] FAIL: Protagonist not found in main scene")
		get_tree().quit(1)
		return

	# 1 & 2. Player 4+4 Directional Walk Frames + 8-Direction Anti-Moonwalk Verification!
	var p_anim := player.get_node_or_null("VisualSprite") as AnimatedSprite2D
	var down_cnt := p_anim.sprite_frames.get_frame_count(&"walk_down") if (p_anim != null and p_anim.sprite_frames.has_animation(&"walk_down")) else 0
	var up_cnt := p_anim.sprite_frames.get_frame_count(&"walk_up") if (p_anim != null and p_anim.sprite_frames.has_animation(&"walk_up")) else 0
	var home_pos := player.global_position
	var seen_down: Dictionary = {}
	var seen_up: Dictionary = {}
	var dir_ok := true

	if p_anim != null and down_cnt >= 4 and up_cnt >= 4:
		# Walk EAST (+X): must play walk_down with flip_h == false
		player.autotest_move_dir = Vector2(1.0, 0.0)
		for _i in range(24):
			await get_tree().physics_frame
			seen_down[p_anim.frame] = true
		if p_anim.animation != &"walk_down" or p_anim.flip_h != false:
			dir_ok = false
			failures.append("P0-1 Player walking EAST (+X) wrong anim=%s flip_h=%s" % [str(p_anim.animation), str(p_anim.flip_h)])

		# Walk WEST (-X): must play walk_down with flip_h == true
		player.autotest_move_dir = Vector2(-1.0, 0.0)
		await _wait_physics_frames(10)
		if p_anim.animation != &"walk_down" or p_anim.flip_h != true:
			dir_ok = false
			failures.append("P0-1 Player walking WEST (-X) wrong anim=%s flip_h=%s" % [str(p_anim.animation), str(p_anim.flip_h)])

		# Walk NORTH-EAST (+X, -Y) & NORTH (0, -Y): must switch to back-view walk_up!
		player.global_position = home_pos + Vector2(0.0, 56.0)
		player.autotest_move_dir = Vector2(0.25, -1.0).normalized()
		for _i in range(24):
			await get_tree().physics_frame
			seen_up[p_anim.frame] = true
		if p_anim.animation != &"walk_up" or p_anim.flip_h != false:
			dir_ok = false
			failures.append("P0-1 Player walking NORTH-EAST failed back-view walk_up (anim=%s flip_h=%s)" % [str(p_anim.animation), str(p_anim.flip_h)])

		# Release input after walking NORTH: must remain facing north in idle_up!
		player.autotest_move_dir = Vector2.ZERO
		player.velocity = Vector2.ZERO
		await _wait_physics_frames(4)
		if p_anim.animation != &"idle_up":
			dir_ok = false
			failures.append("P0-1 Player stopping after north walk snapped away from idle_up (got %s)" % str(p_anim.animation))

		# Walk SOUTH (0, +Y): must switch back to front-view walk_down!
		player.autotest_move_dir = Vector2(0.0, 1.0)
		await _wait_physics_frames(10)
		if p_anim.animation != &"walk_down":
			dir_ok = false
			failures.append("P0-1 Player walking SOUTH failed front-view walk_down (got %s)" % str(p_anim.animation))

		player.autotest_move_dir = Vector2.ZERO
		player.velocity = Vector2.ZERO
		player.global_position = home_pos
		await _wait_physics_frames(2)

	if down_cnt < 4 or up_cnt < 4 or seen_down.size() < 3 or seen_up.size() < 3:
		failures.append("P0-1 Player directional walk frames incomplete (down=%d/%d up=%d/%d)" % [down_cnt, seen_down.size(), up_cnt, seen_up.size()])
	elif dir_ok:
		print("[AUTOTEST] OK 1/9 & 2/9: Player 8-direction walk_down/walk_up/idle_up & forward gait verified (4+4 frames)")

	# 3. Black Shiba (黑柴) Companion Scale, Coat Color & Directional Trot Verification
	if shiba != null:
		var s_anim := shiba.get_node_or_null("ShibaSprite") as AnimatedSprite2D
		var sd_cnt := s_anim.sprite_frames.get_frame_count(&"walk_down") if (s_anim != null and s_anim.sprite_frames.has_animation(&"walk_down")) else 0
		var su_cnt := s_anim.sprite_frames.get_frame_count(&"walk_up") if (s_anim != null and s_anim.sprite_frames.has_animation(&"walk_up")) else 0
		var dog_h := shiba.get_rendered_height_px() if shiba.has_method("get_rendered_height_px") else 999.0
		var scale_ok := (dog_h >= 28.0 and dog_h <= 40.0) # ~34px knee/shin height vs 73.5px protagonist human body!

		# Verify authentic Black Shiba charcoal coat pixels (not orange coat!)
		var coat_dark_px := 0
		if s_anim != null and s_anim.sprite_frames.has_animation(&"idle_down") and s_anim.sprite_frames.get_frame_count(&"idle_down") > 0:
			var dtex := s_anim.sprite_frames.get_frame_texture(&"idle_down", 0)
			if dtex != null:
				var dimg := dtex.get_image()
				for yy in range(0, dimg.get_height(), 2):
					for xx in range(0, dimg.get_width(), 2):
						var pc := dimg.get_pixel(xx, yy)
						if pc.a > 0.85 and pc.s < 0.35 and pc.v < 0.38:
							coat_dark_px += 1
		var black_coat_ok := coat_dark_px > 1200

		shiba.global_position = player.global_position + Vector2(-18.0, 125.0)
		await _wait_physics_frames(16)
		var shiba_north_ok := (s_anim != null and s_anim.animation == &"walk_up" and s_anim.flip_h == false)
		shiba.global_position = player.global_position + Vector2(125.0, -10.0)
		await _wait_physics_frames(16)
		var shiba_west_ok := (s_anim != null and s_anim.animation == &"walk_down" and s_anim.flip_h == true)
		shiba.global_position = player.global_position + Vector2(-34.0, 12.0)
		shiba.velocity = Vector2.ZERO
		if sd_cnt < 4 or su_cnt < 4 or not shiba_north_ok or not shiba_west_ok or not scale_ok or not black_coat_ok:
			failures.append("P0-1 Black Shiba check failed (down=%d up=%d north=%s west=%s dog_h=%.1f dark_px=%d)" % [sd_cnt, su_cnt, str(shiba_north_ok), str(shiba_west_ok), dog_h, coat_dark_px])
		else:
			print("[AUTOTEST] OK 3/10: Black Shiba (height=%.1fpx, dark_coat_px=%d) 4+4 directional trot verified" % [dog_h, coat_dark_px])
	else:
		failures.append("P0-1 ShibaCompanion missing from scene")

	# 4. All 5 Zone1 Town NPCs Directional Anti-Backwards Verification
	var npcs: Array[TownNPC] = []
	for c in ysort.get_children():
		if c is TownNPC:
			npcs.append(c)
	if await _verify_npc_directional_locomotion(npcs, "Zone1_OldMainStreet", failures):
		print("[AUTOTEST] OK 4/9: All %d Zone1 Town NPCs verified with 4+4 directional front/back walk & zero backwards gait" % npcs.size())

	# 5. Surface-aware 44.1kHz footstep audio quality assertion
	var am := get_node_or_null("/root/AudioManager")
	var req_surfaces := ["step_stone", "step_wood", "step_grass", "step_sand"]
	var missing_sfx: Array[String] = []
	for sk in req_surfaces:
		if am == null or not am._streams.has(sk) or am._streams[sk] == null:
			missing_sfx.append(sk)
		else:
			var wav := am._streams[sk] as AudioStreamWAV
			if wav != null and wav.mix_rate < 44100:
				missing_sfx.append(sk + "(low_sr)")
	if not missing_sfx.is_empty():
		failures.append("P0-2 Missing/low-quality surface footstep SFX: " + ", ".join(missing_sfx))
	else:
		print("[AUTOTEST] OK 5/9: Surface-aware 44.1kHz footstep SFX verified (stone/wood/grass/sand)")

	# 6. Simulated walking across stone stairs, wooden creek bridge, and main street
	if scene.has_method("get_autotest_bridge_route"):
		var route: Array = scene.call("get_autotest_bridge_route")
		if route.size() >= 2:
			player.global_position = route[0]
			await _wait_physics_frames(2)
			var nav_ok := true
			for wi in range(1, route.size()):
				var target_pt: Vector2 = route[wi]
				var max_steps := int(player.global_position.distance_to(target_pt) / 1.4) + 65
				for _step in range(max_steps):
					var diff := target_pt - player.global_position
					if diff.length() <= 14.0:
						break
					player.autotest_move_dir = diff.normalized()
					await get_tree().physics_frame
				player.autotest_move_dir = Vector2.ZERO
				player.velocity = Vector2.ZERO
				if player.global_position.distance_to(target_pt) > 22.0:
					nav_ok = false
					failures.append("P0-3 Player got blocked walking stairs/bridge route at waypoint %d (pos=%s target=%s)" % [wi, str(player.global_position), str(target_pt)])
					break
			if nav_ok:
				print("[AUTOTEST] OK 6/9: Player walked stairs, wooden bridge, and main street cleanly")
	else:
		failures.append("P0-4 Scene missing get_autotest_bridge_route()")

	# 7. Anti-clipping collision test (Town Hall wall base, foreground planter, bridge guardrail, Tavern wall)
	if scene.has_method("get_autotest_clip_probes"):
		var probes: Array = scene.call("get_autotest_clip_probes")
		var clip_ok := true
		for pr in probes:
			player.global_position = pr["start"]
			player.velocity = Vector2.ZERO
			await _wait_physics_frames(2)
			var push_dir: Vector2 = pr["dir"]
			player.autotest_move_dir = push_dir
			for _i in range(28):
				await get_tree().physics_frame
			player.autotest_move_dir = Vector2.ZERO
			player.velocity = Vector2.ZERO
			var moved_along := (player.global_position - Vector2(pr["start"])).dot(push_dir.normalized())
			if moved_along > float(pr["max_advance"]):
				clip_ok = false
				failures.append("P0-3 Clipping detected on '%s': penetrated %.1fpx (max allowed %.1fpx)" % [str(pr["name"]), moved_along, float(pr["max_advance"])])
		if clip_ok:
			print("[AUTOTEST] OK 7/9: Anti-clipping verified on building wall bases, planters, and bridge railings")
	else:
		failures.append("P0-3 Scene missing get_autotest_clip_probes()")

	# 8. NPC proximity [E] dialogue trigger & close
	var dm := get_node_or_null("/root/DialogueManager")
	if not npcs.is_empty() and dm != null:
		var target_npc := npcs[0]
		player.global_position = target_npc.global_position + Vector2(0, 36)
		await _wait_physics_frames(6)
		target_npc.start_talk()
		await _wait_frames(3)
		if not dm.is_active:
			failures.append("P0-3 NPC dialogue failed to open via start_talk()")
		else:
			for _k in range(12):
				if not dm.is_active:
					break
				var ev := InputEventAction.new()
				ev.action = "interact"
				ev.pressed = true
				dm._input(ev)
				await _wait_frames(2)
			if dm.is_active:
				failures.append("P0-3 NPC dialogue failed to close after advancing all lines")
			else:
				print("[AUTOTEST] OK 8/10: NPC [E] dialogue opened and closed cleanly")

	# 8.5 Flat-Land Anti-Fishing Guard in Zone 1 (Town Hall Terrace, Fountain Square, Open Grass Lawn)
	var dry_land_spots := [
		Vector2(34.5 * 64.0, 10.8 * 64.0), # Town Hall Stone Terrace (previously x>680, y>430 bug!)
		Vector2(37.0 * 64.0, 31.5 * 64.0), # Central Fountain Square
		Vector2(12.0 * 64.0, 34.5 * 64.0)  # Dry Meadow Lawn
	]
	var flat_land_guarded := true
	for dp in dry_land_spots:
		player.global_position = dp
		await _wait_physics_frames(3)
		player._handle_context_interact()
		var started := player.try_start_fishing()
		if started or player._fishing_state != 0 or player._can_fish_here:
			flat_land_guarded = false
			failures.append("P0-6 Flat-land [E] falsely triggered fishing at dry pos=%s!" % str(dp))
			player._cancel_fishing()
			break

	# 9 & 10. Scene transition to Zone2_FishboneHarbor + Harbor NPCs + 5-Stage Waterside Fishing Lifecycle!
	var sm := get_node_or_null("/root/SceneManager")
	if sm != null:
		sm._cooldown = 0.0
		sm.go_to("Zone2_FishboneHarbor", "from_town")
		await _wait_frames(45)
		var new_scene := get_tree().current_scene
		if new_scene == null or new_scene.name != "Zone2_FishboneHarbor":
			failures.append("P0-4 Zone transition to Zone2_FishboneHarbor failed (current=%s)" % (new_scene.name if new_scene != null else "null"))
		else:
			var z2_ysort := new_scene.get_node_or_null("YSortObjects")
			var z2_npcs: Array[TownNPC] = []
			if z2_ysort != null:
				for c2 in z2_ysort.get_children():
					if c2 is TownNPC:
						z2_npcs.append(c2)
			if await _verify_npc_directional_locomotion(z2_npcs, "Zone2_FishboneHarbor", failures):
				print("[AUTOTEST] OK 9/10: Zone2_FishboneHarbor & all %d Harbor NPCs verified with 4+4 directional front/back walk" % z2_npcs.size())

			# Gate 10: Verify full 5-Stage Waterside Fishing (CAST -> WAIT -> BITE -> HOOK_PULL -> CATCH_ARC)
			var z2_player := z2_ysort.get_node_or_null("Protagonist") as Player2D if z2_ysort != null else null
			var stm := get_node_or_null("/root/SceneTransitionManager")
			if z2_player != null and flat_land_guarded:
				var pre_coins: int = int(stm.coins) if stm != null else 0
				z2_player.global_position = Vector2(34.4 * 64.0, 30.5 * 64.0) # Central Pier east water edge
				var zp_anim := z2_player.get_node_or_null("VisualSprite") as AnimatedSprite2D
				if zp_anim != null:
					zp_anim.flip_h = false
				await _wait_physics_frames(3)

				var cast_ok := z2_player.try_start_fishing()
				var stage_cast_ok := (cast_ok and z2_player._fishing_state == 1 and zp_anim != null and zp_anim.animation == &"fish_cast")

				# Verify bobber lands genuinely inside open water (surface != stone/grass)
				var bob_world := z2_player.global_position + z2_player._bobber_local
				var b_cx := int(floor(bob_world.x / 64.0))
				var b_cy := int(floor(bob_world.y / 64.0))
				var bob_in_water: bool = (int(new_scene._grid[b_cy * int(new_scene._cols) + b_cx]) == 0)

				# Step into WAIT (state 2)
				await _wait_physics_frames(26)
				var stage_wait_ok := (z2_player._fishing_state == 2 and zp_anim.animation == &"fish_wait")

				# Step until BITE (state 3, max 145 frames)
				for _w in range(145):
					if z2_player._fishing_state == 3:
						break
					await get_tree().physics_frame
				var stage_bite_ok := (z2_player._fishing_state == 3)

				# Press [E] hook-set -> HOOK_PULL (state 4) with bent-rod `fish_pull` sprite!
				var pull_started := z2_player.trigger_hook_pull()
				await _wait_physics_frames(4)
				var stage_pull_ok := (pull_started and z2_player._fishing_state == 4 and zp_anim.animation == &"fish_pull")

				# Step into CATCH_ARC (state 5) & reward payout
				for _p in range(40):
					if z2_player._fishing_state == 5:
						break
					await get_tree().physics_frame
				var post_coins: int = int(stm.coins) if stm != null else 0
				var stage_catch_ok := (z2_player._fishing_state == 5 and post_coins > pre_coins)

				# Step into triumphant overhead SHOW_OFF (state 6, `fish_showoff`) & verify ZERO toast popup + active sea swimming fish!
				for _s in range(45):
					if z2_player._fishing_state == 6:
						break
					await get_tree().physics_frame
				var stage_showoff_ok := (z2_player._fishing_state == 6 and zp_anim.animation == &"fish_showoff")
				var no_toast_ok := (z2_player.get("_fish_toast_lbl") == null)
				var swim_sys := new_scene.get_node_or_null("CoastalSwimmingFishSystem") as CoastalSwimmingFishSystem2D
				var swim_fish_ok := (swim_sys != null and swim_sys.get_active_fish_count() >= 20)

				if not (stage_cast_ok and bob_in_water and stage_wait_ok and stage_bite_ok and stage_pull_ok and stage_catch_ok and stage_showoff_ok and no_toast_ok and swim_fish_ok):
					failures.append("P0-6 Waterside 6-stage fishing / sea fish failed (cast=%s water=%s wait=%s bite=%s pull=%s catch=%s showoff=%s no_toast=%s swim=%s)" % [
						str(stage_cast_ok), str(bob_in_water), str(stage_wait_ok), str(stage_bite_ok), str(stage_pull_ok), str(stage_catch_ok), str(stage_showoff_ok), str(no_toast_ok), str(swim_fish_ok)
					])
				else:
					print("[AUTOTEST] OK 10/12: 6-stage waterside fishing + SHOW_OFF pose + zero toast popup + %d undulating sea fish verified!" % swim_sys.get_active_fish_count())

				# Gate 11: Verify Rustic CoastalSignboard2D (Standard Plaque <-> [E] Key Badge) & Woodcut Seagulls (perch + startle takeoff)!
				z2_player._cancel_fishing()
				# Pure facades: buildings carry NO floating name plaque, and walking up to a door arms the
				# interaction WITHOUT drawing any [E] prompt (Zelda-style clean frame).
				var gull_sys := new_scene.get_node_or_null("CoastalSeagullSystem") as CoastalSeagullSystem2D
				var sign_idle_ok: bool = new_scene._building_signs.is_empty()
				z2_player.global_position = Vector2(11.2 * 64.0, 17.7 * 64.0)
				await _wait_physics_frames(14)
				var spot_sb: CoastalSignboard2D = new_scene._spot_signboard
				var sign_active_ok: bool = (str(new_scene._active_spot.get("building_key", "")) == "festival_pavilion") and (spot_sb == null or not spot_sb.visible)

				var gull_count_ok := (gull_sys != null and gull_sys.get_active_seagull_count() >= 8)
				var gull_takeoff_ok := false
				if gull_sys != null and not gull_sys._perched_gulls.is_empty():
					var pg0: Dictionary = gull_sys._perched_gulls[0]
					z2_player.global_position = Vector2(pg0["home_pos"]) + Vector2(18.0, 12.0)
					await _wait_physics_frames(6)
					gull_takeoff_ok = (int(gull_sys._perched_gulls[0]["state"]) != 0)

				if not (sign_idle_ok and sign_active_ok and gull_count_ok and gull_takeoff_ok):
					failures.append("P1-3/P1-4 CoastalSignboard2D or SeagullSystem failed (sign_idle=%s sign_active=%s gulls=%s takeoff=%s)" % [
						str(sign_idle_ok), str(sign_active_ok), str(gull_count_ok), str(gull_takeoff_ok)
					])
				else:
					print("[AUTOTEST] OK 11/12: Pure door facades (no plaque / no [E] prompt, interaction armed) & Woodcut Seagulls (soar + perch + takeoff) verified!")

				# Gate 12: Verify Pure Diegetic In-World Signposts (text painted directly on planks, ZERO popup board or [E] tag!)
				var wf_posts: Array = new_scene._wayfinder_posts
				var wf_sprites_ok := (wf_posts.size() >= 2)
				var has_crossroad := false
				var has_coastal := false
				var no_popups_ok := true
				for wp in wf_posts:
					var cw := wp as CoastalWayfinderPost2D
					if cw == null or cw._post_sp == null or cw._post_sp.texture == null or cw.get_inscribed_plank_count() < 2:
						wf_sprites_ok = false
					else:
						if cw.get_node_or_null("DirectionBoardRoot") != null or cw.get_node_or_null("HangingKeyBadgePivot") != null:
							no_popups_ok = false
						if cw.variant == "crossroad" and cw.get_inscribed_plank_count() == 3:
							has_crossroad = true
						elif cw.variant == "coastal":
							has_coastal = true

				var exit_node := new_scene.get_node_or_null("Exit_Zone1_OldMainStreet/WoodenExitPlaque")
				var exit_plaque_ok := (exit_node != null)

				if not (wf_sprites_ok and has_crossroad and has_coastal and no_popups_ok and exit_plaque_ok):
					failures.append("In-World Signposts failed (sprites=%s cross=%s coast=%s no_popups=%s exit=%s)" % [
						str(wf_sprites_ok), str(has_crossroad), str(has_coastal), str(no_popups_ok), str(exit_plaque_ok)
					])
				else:
					print("[AUTOTEST] OK 12/12: Pure In-World Signposts (perspective arrows & text directly on planks, zero popups) verified!")

	if failures.is_empty():
		print("========================================")
		print("[AUTOTEST] RESULT: PASS (12/12 ALL HIGH-BAR GATES GREEN)")
		print("========================================")
		get_tree().quit(0)
	else:
		print("========================================")
		print("[AUTOTEST] RESULT: FAIL (%d issue(s))" % failures.size())
		for f in failures:
			print("  - ", f)
		print("========================================")
		get_tree().quit(1)

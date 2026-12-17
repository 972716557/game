extends CharacterBody2D
class_name Player2D

## Playable 2.5D Isometric Protagonist:
## - 8-direction canonical locomotion (`idle_down`, `idle_up`, `walk_down` 4f, `walk_up` 4f)
## - Frame-synced 44.1kHz surface-aware footsteps (`stone`, `wood`, `grass`, `sand`)
## - Strict Waterside-Only 5-Stage Woodcut-Gouache Fishing System (ZERO flat-land misfires!):
##     Stage 1 (CAST):      `fish_cast` whip pose + parabolic bobber flight + `rod_cast` whoosh
##     Stage 2 (WAIT):      `fish_wait` pose + `bobber_plop` splash rings + slack catenary line + nibble tease
##     Stage 3 (BITE):      Submerged bobber splash + `fish_bite` alert + `! [E] 提竿！` reactive hook window
##     Stage 4 (HOOK_PULL): `fish_pull` heroic lean-back bent-rod struggle + taut vibrating line + churning foam
##     Stage 5 (CATCH_ARC): Hand-painted woodcut fish (`sardine`/`mackerel`/`seabass`) leaps in parabolic arc + toast

@export var walk_speed: float = 180.0
@export var sprint_speed: float = 260.0
@export var swim_speed: float = 135.0
@export var iso_y_scale: float = 0.7

const INK := Color(0.14, 0.12, 0.11, 0.94)
const SPRITE_SCALE := 0.50
const WALK_FPS := 7.8
const FRAME_SIZE := 256
const FEET_OFFSET_Y := -103.0

# Exact calibrated rod-tip & raised-hands show-off offsets (measured from 640x590 canonical sprites at scale 98/480)
const ROD_TIP_CAST     := Vector2(62.2, -91.8)
const ROD_TIP_WAIT     := Vector2(58.4, -87.4)
const ROD_TIP_PULL     := Vector2(45.2, -90.8)
const ROD_TIP_UP       := Vector2(45.0, -102.0)
const SHOWOFF_FISH_POS := Vector2(-0.3, -88.7)

enum FishState { IDLE = 0, CAST = 1, WAIT = 2, BITE = 3, PULL = 4, CATCH_ARC = 5, SHOW_OFF = 6 }

const FISH_CATALOG := [
	{"id": "sardine",  "name": "银纹沙丁鱼", "val": 18},
	{"id": "mackerel", "name": "青花鲭鱼",   "val": 28},
	{"id": "snapper",  "name": "珊瑚红鲷",   "val": 38},
	{"id": "puffer",   "name": "圆滚刺豚",   "val": 42},
	{"id": "seabass",  "name": "金鳍海鲈",   "val": 48}
]

var shiba_ref: ShibaFollower2D
var hud_ref: MinimalHarborHUD
var world_bounds: Rect2 = Rect2(48.0, 175.0, 1197.0, 520.0)
var active_portal_name: String = ""
var active_portal_cb: Callable = Callable()
var nearby_npc: Node2D = null
var autotest_move_dir: Vector2 = Vector2.ZERO

var _anim_sprite: AnimatedSprite2D
var _using_theme_sprite: bool = false
var _facing_up: bool = false
var _base_sprite_scale: float = SPRITE_SCALE
var _base_feet_offset_y: float = FEET_OFFSET_Y
var _swim_mat: ShaderMaterial
var _is_moving: bool = false
var _is_swimming: bool = false
var _is_sleeping: bool = false
var _in_shallow_surf: bool = false
var _can_dive: bool = false
var _is_diving: bool = false
var _breath_time: float = 0.0
var _surf_splashes: Array[Dictionary] = []
var _water_rings: Array[Dictionary] = []
var _dive_prompt_sign: CoastalSignboard2D
var _catch_fx_overlay: Node2D
var _step_cooldown: float = 0.0
var _last_walk_frame: int = -1

# 5-Stage Waterside Fishing State
var _fishing_state: int = FishState.IDLE
var _fish_timer: float = 0.0
var _fish_stage_dur: float = 0.35
var _bobber_local: Vector2 = Vector2.ZERO
var _cast_facing_up: bool = false
var _nibble_triggered: bool = false
var _nibble_offset: float = 0.0
var _fish_check_timer: float = 0.0
var _can_fish_here: bool = false
var _cached_water_target: Dictionary = {}
var _fishing_input_lock: int = 0
var _caught_fish_textures: Dictionary = {}
var _active_catch: Dictionary = {}


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	var col := CollisionShape2D.new()
	col.name = "FeetCollider"
	var cap := CapsuleShape2D.new()
	cap.radius = 7.0
	cap.height = 24.0
	col.shape = cap
	col.rotation = PI * 0.5
	col.position = Vector2(0.0, -2.0)
	add_child(col)

	_setup_animated_sprite()
	_setup_prompts_and_toasts()


func _setup_animated_sprite() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")

	for aname in [&"idle_down", &"idle_up", &"idle", &"fish_cast", &"fish_wait", &"fish_pull", &"fish_showoff"]:
		frames.add_animation(aname)
		frames.set_animation_speed(aname, 1.0)
		frames.set_animation_loop(aname, true)

	for wname in [&"walk_down", &"walk_up", &"walk"]:
		frames.add_animation(wname)
		frames.set_animation_speed(wname, WALK_FPS)
		frames.set_animation_loop(wname, true)

	frames.add_animation(&"sleep")
	frames.set_animation_speed(&"sleep", 3.2)
	frames.set_animation_loop(&"sleep", true)

	var stm_script := preload("res://scripts/SceneTransitionManager.gd")
	var theme_res := preload("res://scripts/ArtTheme.gd").get_active()
	var dset: Dictionary = theme_res.get_npc_directional_set("protagonist_young") if theme_res.has_method("get_npc_directional_set") else {}
	var idle_down_tex: Texture2D = stm_script.load_tex(str(dset.get("idle_down", theme_res.get_npc_sprite_path("protagonist_young"))))
	var idle_up_tex: Texture2D = stm_script.load_tex(str(dset.get("idle_up", "")))

	for i in range(4):
		var stex := stm_script.load_tex("res://assets/sprites/sleep/player_sleep_%d.png" % i)
		if stex != null:
			frames.add_frame(&"sleep", stex)

	if idle_down_tex != null:
		_using_theme_sprite = true
		_base_sprite_scale = 98.0 / 480.0
		_base_feet_offset_y = -289.0 # 320x590 & 640x590 feet at y=584
		frames.add_frame(&"idle_down", idle_down_tex)
		frames.add_frame(&"idle", idle_down_tex)
		frames.add_frame(&"idle_up", idle_up_tex if idle_up_tex != null else idle_down_tex)

		for wp in dset.get("walk_down", []):
			var wtex: Texture2D = stm_script.load_tex(str(wp))
			if wtex != null:
				frames.add_frame(&"walk_down", wtex)
				frames.add_frame(&"walk", wtex)
		for wp_u in dset.get("walk_up", []):
			var wutex: Texture2D = stm_script.load_tex(str(wp_u))
			if wutex != null:
				frames.add_frame(&"walk_up", wutex)

		var fpaths: Dictionary = theme_res.get_hero_fishing_paths() if theme_res.has_method("get_hero_fishing_paths") else {}
		var tex_cast: Texture2D = stm_script.load_tex(str(fpaths.get("cast", "")))
		var tex_wait: Texture2D = stm_script.load_tex(str(fpaths.get("wait", "")))
		var tex_pull: Texture2D = stm_script.load_tex(str(fpaths.get("pull", "")))
		var tex_show: Texture2D = stm_script.load_tex(str(fpaths.get("showoff", "")))
		frames.add_frame(&"fish_cast", tex_cast if tex_cast != null else idle_down_tex)
		frames.add_frame(&"fish_wait", tex_wait if tex_wait != null else idle_down_tex)
		frames.add_frame(&"fish_pull", tex_pull if tex_pull != null else idle_down_tex)
		frames.add_frame(&"fish_showoff", tex_show if tex_show != null else idle_down_tex)

		var cpaths: Dictionary = theme_res.get_caught_fish_paths() if theme_res.has_method("get_caught_fish_paths") else {}
		for fk in cpaths.keys():
			var ctex: Texture2D = stm_script.load_tex(str(cpaths[fk]))
			if ctex != null:
				_caught_fish_textures[str(fk)] = ctex

	_anim_sprite = AnimatedSprite2D.new()
	_anim_sprite.name = "VisualSprite"
	_anim_sprite.sprite_frames = frames
	_anim_sprite.centered = true
	_anim_sprite.offset = Vector2(0.0, _base_feet_offset_y)
	_anim_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
	_anim_sprite.flip_h = false
	var swim_shader := load("res://shaders/swim_waterline_2d.gdshader") as Shader
	if swim_shader != null:
		_swim_mat = ShaderMaterial.new()
		_swim_mat.shader = swim_shader
		_swim_mat.set_shader_parameter("waterline_uv_y", 1.0)
		_anim_sprite.material = _swim_mat
	_anim_sprite.play(&"idle_down")
	add_child(_anim_sprite)

	_catch_fx_overlay = Node2D.new()
	_catch_fx_overlay.name = "CatchShowOffOverlay"
	_catch_fx_overlay.draw.connect(_draw_catch_overlay)
	add_child(_catch_fx_overlay)


func _setup_prompts_and_toasts() -> void:
	_dive_prompt_sign = CoastalSignboard2D.new()
	_dive_prompt_sign.name = "PlayerPromptSignboard"
	_dive_prompt_sign.position = Vector2(0.0, -132.0)
	_dive_prompt_sign.z_index = 26
	_dive_prompt_sign.setup("抛竿垂钓", "fishing_spot", true, true)
	_dive_prompt_sign.visible = false
	add_child(_dive_prompt_sign)


func set_shallow_surf(active: bool) -> void:
	_in_shallow_surf = active


func set_dive_prompt(active: bool) -> void:
	_can_dive = active
	_refresh_prompt()


func set_portal_prompt(building_name: String, cb: Callable = Callable()) -> void:
	active_portal_name = building_name
	active_portal_cb = cb
	_refresh_prompt()


func set_nearby_npc(npc: Node2D) -> void:
	nearby_npc = npc
	_refresh_prompt()


func _get_facing_vector() -> Vector2:
	var hx := -1.0 if (_anim_sprite != null and _anim_sprite.flip_h) else 1.0
	var vy := -0.75 if _facing_up else 0.35
	return Vector2(hx, vy).normalized()


func _refresh_waterside_status() -> void:
	var sc := get_tree().current_scene
	if sc != null and sc.has_method("find_fishing_water_target") and not _is_swimming and not _is_diving and not _is_sleeping:
		_cached_water_target = sc.call("find_fishing_water_target", global_position, _get_facing_vector())
		_can_fish_here = bool(_cached_water_target.get("can_fish", false))
	else:
		_cached_water_target = {}
		_can_fish_here = false
	_refresh_prompt()


func _refresh_prompt() -> void:
	if _dive_prompt_sign == null:
		return
	if _fishing_state == FishState.BITE:
		var pulse := 1.0 + sin(_breath_time * 18.0) * 0.07
		_dive_prompt_sign.set_title_and_key("咬钩提竿！", "[E]", "fishing_spot")
		_dive_prompt_sign.set_interact_active(true, "[E]")
		_dive_prompt_sign.scale = Vector2(pulse, pulse)
		_dive_prompt_sign.visible = true
		return

	_dive_prompt_sign.scale = Vector2.ONE
	if _fishing_state != FishState.IDLE:
		_dive_prompt_sign.visible = false
		return

	var sc := get_tree().current_scene
	var zone_spot_busy := (sc != null and sc.has_method("has_active_interact_spot") and bool(sc.call("has_active_interact_spot")))
	if nearby_npc != null or zone_spot_busy:
		_dive_prompt_sign.visible = false
	elif _can_dive and not _is_diving:
		_dive_prompt_sign.set_title_and_key("跳入海中", "[E]", "boatyard")
		_dive_prompt_sign.set_interact_active(true, "[E]")
		_dive_prompt_sign.visible = true
	elif not active_portal_name.is_empty():
		var clean_p := active_portal_name.replace("[E]", "").strip_edges()
		_dive_prompt_sign.set_title_and_key(clean_p if clean_p.begins_with("进入") else ("进入" + clean_p), "[E]", "tavern_0star")
		_dive_prompt_sign.set_interact_active(true, "[E]")
		_dive_prompt_sign.visible = true
	elif _can_fish_here:
		_dive_prompt_sign.set_title_and_key("抛竿垂钓", "[E]", "fishing_spot")
		_dive_prompt_sign.set_interact_active(true, "[E]")
		_dive_prompt_sign.visible = true
	else:
		_dive_prompt_sign.visible = false


func set_swimming(active: bool) -> void:
	if _is_swimming == active:
		return
	_is_swimming = active
	if _swim_mat != null:
		_swim_mat.set_shader_parameter("waterline_uv_y", 0.58 if active else 1.0)
	queue_redraw()


func start_sleep(bed_pos: Vector2) -> void:
	_is_sleeping = true
	_fishing_state = FishState.IDLE
	velocity = Vector2.ZERO
	global_position = bed_pos
	if _dive_prompt_sign != null:
		_dive_prompt_sign.visible = false
	if _anim_sprite != null:
		_anim_sprite.flip_h = false
		_anim_sprite.offset = Vector2.ZERO
		_anim_sprite.position = Vector2.ZERO
		_anim_sprite.rotation = 0.24
		_anim_sprite.scale = Vector2(0.185, 0.185)
		_anim_sprite.play(&"sleep")
	queue_redraw()


func stop_sleep(wake_pos: Vector2) -> void:
	_is_sleeping = false
	global_position = wake_pos
	if _anim_sprite != null:
		_anim_sprite.offset = Vector2(0.0, _base_feet_offset_y)
		_anim_sprite.position = Vector2.ZERO
		_anim_sprite.rotation = 0.0
		_anim_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
		_anim_sprite.play(&"idle_down")
	queue_redraw()


## Starts fishing ONLY if open unbridged water is immediately adjacent (returns false on flat land!)
func try_start_fishing() -> bool:
	if _fishing_state != FishState.IDLE or _is_swimming or _is_diving or _is_sleeping:
		return false
	_refresh_waterside_status()
	if not _can_fish_here or not _cached_water_target.has("water_pos"):
		return false

	var water_world: Vector2 = _cached_water_target["water_pos"]
	_bobber_local = water_world - global_position
	velocity = Vector2.ZERO
	_fishing_input_lock = 2

	# Orient protagonist directly toward the target open water!
	if _anim_sprite != null:
		if absf(_bobber_local.x) > 8.0:
			_anim_sprite.flip_h = (_bobber_local.x < 0.0)
		_cast_facing_up = (_bobber_local.y < -52.0 and absf(_bobber_local.y) > absf(_bobber_local.x) * 1.15)
		_facing_up = _cast_facing_up

	_fishing_state = FishState.CAST
	_fish_stage_dur = 0.34
	_fish_timer = _fish_stage_dur
	_nibble_triggered = false
	_nibble_offset = 0.0
	if _anim_sprite != null:
		_anim_sprite.play(&"idle_up" if _cast_facing_up else &"fish_cast")

	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_sfx("rod_cast", -8.0)
	_refresh_prompt()
	queue_redraw()
	return true


## Hooks the biting fish when player presses [E] during BITE window (also exposed for QA harness!)
func trigger_hook_pull() -> bool:
	if _fishing_state != FishState.BITE:
		return false
	_fishing_state = FishState.PULL
	_fish_stage_dur = 0.46
	_fish_timer = _fish_stage_dur
	_fishing_input_lock = 2
	if _anim_sprite != null:
		_anim_sprite.play(&"idle_up" if _cast_facing_up else &"fish_pull")
	_spawn_water_splash(_bobber_local, 9, 1.15)
	_spawn_water_ring(_bobber_local, 24.0)
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_sfx("rod_cast", -7.5)
	if shiba_ref != null and global_position.distance_to(shiba_ref.global_position) < 160.0:
		shiba_ref.trigger_pet_joy()
	_refresh_prompt()
	return true


func _cancel_fishing() -> void:
	_fishing_state = FishState.IDLE
	_nibble_offset = 0.0
	if _anim_sprite != null:
		_anim_sprite.rotation = 0.0
		_anim_sprite.position = Vector2.ZERO
		_anim_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
	_refresh_prompt()
	queue_redraw()
	if _catch_fx_overlay != null:
		_catch_fx_overlay.queue_redraw()


func _spawn_water_splash(center_local: Vector2, count: int, power: float = 1.0) -> void:
	for _i in range(count):
		_surf_splashes.append({
			"pos": center_local + Vector2(randf_range(-8.0, 8.0), randf_range(-3.0, 3.0)),
			"vel": Vector2(randf_range(-42.0, 42.0) * power, randf_range(-78.0, -34.0) * power),
			"life": randf_range(0.28, 0.44)
		})


func _spawn_water_ring(center_local: Vector2, max_r: float = 22.0) -> void:
	_water_rings.append({
		"pos": center_local,
		"age": 0.0,
		"dur": 0.65,
		"max_r": max_r
	})


func _get_active_rod_tip_local() -> Vector2:
	var flip_sign := -1.0 if (_anim_sprite != null and _anim_sprite.flip_h) else 1.0
	if _cast_facing_up:
		return Vector2(ROD_TIP_UP.x * flip_sign, ROD_TIP_UP.y)
	match _fishing_state:
		FishState.CAST:
			return Vector2(ROD_TIP_CAST.x * flip_sign, ROD_TIP_CAST.y)
		FishState.PULL:
			return Vector2(ROD_TIP_PULL.x * flip_sign, ROD_TIP_PULL.y)
		FishState.CATCH_ARC:
			var u := 1.0 - clampf(_fish_timer / maxf(0.01, _fish_stage_dur), 0.0, 1.0)
			var base := ROD_TIP_PULL.lerp(ROD_TIP_WAIT, clampf(u * 1.8, 0.0, 1.0))
			return Vector2(base.x * flip_sign, base.y)
		_:
			return Vector2(ROD_TIP_WAIT.x * flip_sign, ROD_TIP_WAIT.y + _nibble_offset * 0.45)


func _physics_process(delta: float) -> void:
	_breath_time += delta
	if _fishing_input_lock > 0:
		_fishing_input_lock -= 1

	for i in range(_surf_splashes.size() - 1, -1, -1):
		_surf_splashes[i]["life"] -= delta
		_surf_splashes[i]["pos"] += _surf_splashes[i]["vel"] * delta
		_surf_splashes[i]["vel"].y += 165.0 * delta
		if _surf_splashes[i]["life"] <= 0.0:
			_surf_splashes.remove_at(i)

	for ri in range(_water_rings.size() - 1, -1, -1):
		_water_rings[ri]["age"] += delta
		if _water_rings[ri]["age"] >= _water_rings[ri]["dur"]:
			_water_rings.remove_at(ri)

	if _is_diving or _is_sleeping:
		queue_redraw()
		return

	var dm := get_node_or_null("/root/DialogueManager")
	if dm != null and bool(dm.is_active):
		velocity = Vector2.ZERO
		if _fishing_state != FishState.IDLE:
			_cancel_fishing()
		_update_animation(false, false)
		queue_redraw()
		return

	var raw_move := autotest_move_dir
	if raw_move == Vector2.ZERO:
		raw_move = Vector2(
			Input.get_axis("move_left", "move_right"),
			Input.get_axis("move_up", "move_down")
		)

	# Process active 6-stage fishing state machine
	if _fishing_state != FishState.IDLE:
		_process_fishing_state(delta, raw_move)
		queue_redraw()
		if _catch_fx_overlay != null:
			_catch_fx_overlay.queue_redraw()
		return

	_fish_check_timer -= delta
	if _fish_check_timer <= 0.0:
		_fish_check_timer = 0.12
		_refresh_waterside_status()

	if Input.is_action_just_pressed("interact") and _fishing_input_lock <= 0:
		_handle_context_interact()
		if _fishing_state != FishState.IDLE:
			queue_redraw()
			return

	var input_dir := raw_move.normalized() if raw_move.length() > 0.0 else Vector2.ZERO
	var sprinting := Input.is_action_pressed("sprint") and not _is_swimming
	var target_speed := swim_speed if _is_swimming else (sprint_speed if sprinting else walk_speed)
	var desired_vel := Vector2(input_dir.x * target_speed, input_dir.y * target_speed * iso_y_scale)

	var accel := 7.0 if _is_swimming else 14.0
	velocity = velocity.lerp(desired_vel, 1.0 - exp(-accel * delta))
	if input_dir == Vector2.ZERO and velocity.length() < 4.0:
		velocity = Vector2.ZERO

	move_and_slide()

	position.x = clampf(position.x, world_bounds.position.x, world_bounds.position.x + world_bounds.size.x)
	position.y = clampf(position.y, world_bounds.position.y, world_bounds.position.y + world_bounds.size.y)

	_is_moving = velocity.length() > 10.0
	if _step_cooldown > 0.0:
		_step_cooldown = maxf(0.0, _step_cooldown - delta)

	if _in_shallow_surf and _is_moving and randf() < 0.35:
		_surf_splashes.append({
			"pos": Vector2(randf_range(-10.0, 10.0), -2.0),
			"vel": Vector2(randf_range(-28.0, 28.0), randf_range(-48.0, -24.0)),
			"life": 0.32
		})
	_update_animation(_is_moving, sprinting, input_dir)

	if _is_moving and not _is_swimming and _anim_sprite != null and (_anim_sprite.animation == &"walk_down" or _anim_sprite.animation == &"walk_up" or _anim_sprite.animation == &"walk"):
		var cur_f := _anim_sprite.frame
		if cur_f != _last_walk_frame:
			_last_walk_frame = cur_f
			if (cur_f == 0 or cur_f == 2) and _step_cooldown <= 0.0:
				_step_cooldown = 0.15
				var am := get_node_or_null("/root/AudioManager")
				if am != null:
					var surf := "stone"
					var sc := get_tree().current_scene
					if sc != null and sc.has_method("get_surface_at_world_pos"):
						surf = str(sc.call("get_surface_at_world_pos", global_position))
					if am.has_method("play_footstep_surface"):
						am.play_footstep_surface(surf)
					else:
						am.play_footstep()
	else:
		_last_walk_frame = -1

	queue_redraw()


func _process_fishing_state(delta: float, raw_move: Vector2) -> void:
	velocity = Vector2.ZERO
	_fish_timer -= delta
	var flip_sign := -1.0 if (_anim_sprite != null and _anim_sprite.flip_h) else 1.0
	var interact_pressed := Input.is_action_just_pressed("interact") and _fishing_input_lock <= 0

	match _fishing_state:
		FishState.CAST:
			var u := 1.0 - clampf(_fish_timer / maxf(0.01, _fish_stage_dur), 0.0, 1.0)
			if _anim_sprite != null:
				_anim_sprite.play(&"idle_up" if _cast_facing_up else &"fish_cast")
				# Energetic wind-up (-0.13 rad) -> forward whip (+0.07 rad) -> settle (0.0)
				var whip := lerpf(-0.13, 0.08, clampf(u * 2.2, 0.0, 1.0)) if u < 0.5 else lerpf(0.08, 0.0, (u - 0.5) * 2.0)
				_anim_sprite.rotation = whip * flip_sign
				_anim_sprite.position = Vector2(0.0, -sin(u * PI) * 2.5)
				_anim_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
			if _fish_timer <= 0.0:
				_fishing_state = FishState.WAIT
				_fish_stage_dur = randf_range(1.25, 2.05)
				_fish_timer = _fish_stage_dur
				_spawn_water_splash(_bobber_local, 6, 0.85)
				_spawn_water_ring(_bobber_local, 22.0)
				var am := get_node_or_null("/root/AudioManager")
				if am != null:
					am.play_sfx("bobber_plop", -8.0)

		FishState.WAIT:
			var u_w := 1.0 - clampf(_fish_timer / maxf(0.01, _fish_stage_dur), 0.0, 1.0)
			_nibble_offset = lerpf(_nibble_offset, 0.0, minf(1.0, delta * 12.0))
			if not _nibble_triggered and u_w > 0.52:
				_nibble_triggered = true
				_nibble_offset = 5.5
				_spawn_water_ring(_bobber_local, 15.0)

			if _anim_sprite != null:
				_anim_sprite.play(&"idle_up" if _cast_facing_up else &"fish_wait")
				_anim_sprite.rotation = sin(_breath_time * 2.2) * 0.012 * flip_sign
				var breath := 1.0 + sin(_breath_time * 2.5) * 0.012
				_anim_sprite.scale = Vector2(_base_sprite_scale / sqrt(breath), _base_sprite_scale * breath)
				_anim_sprite.position = Vector2.ZERO

			# Allow cancelling during wait via movement or pressing [E]
			if interact_pressed or (u_w > 0.18 and raw_move.length() > 0.45):
				_cancel_fishing()
				return

			if _fish_timer <= 0.0:
				_fishing_state = FishState.BITE
				_fish_stage_dur = 1.45
				_fish_timer = _fish_stage_dur
				_nibble_offset = 8.5
				_spawn_water_splash(_bobber_local, 8, 1.0)
				_spawn_water_ring(_bobber_local, 26.0)
				var am := get_node_or_null("/root/AudioManager")
				if am != null:
					am.play_sfx("fish_bite", -7.0)
				_refresh_prompt()

		FishState.BITE:
			_refresh_prompt()
			_nibble_offset = 7.5 + sin(_breath_time * 36.0) * 2.5
			if randf() < 0.22:
				_spawn_water_ring(_bobber_local, 18.0)
			if _anim_sprite != null:
				_anim_sprite.play(&"idle_up" if _cast_facing_up else &"fish_wait")
				_anim_sprite.rotation = (0.045 + sin(_breath_time * 34.0) * 0.022) * flip_sign
				_anim_sprite.position = Vector2(flip_sign * 1.5, 0.0)

			if interact_pressed:
				trigger_hook_pull()
				return

			if _fish_timer <= 0.0:
				_cancel_fishing()

		FishState.PULL:
			if _anim_sprite != null:
				_anim_sprite.play(&"idle_up" if _cast_facing_up else &"fish_pull")
				var tug_vib := sin(_breath_time * 44.0) * 0.025
				_anim_sprite.rotation = (-0.04 + tug_vib) * flip_sign
				_anim_sprite.position = Vector2(sin(_breath_time * 48.0) * 1.4, 0.0)
				_anim_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
			if randf() < 0.35:
				_spawn_water_splash(_bobber_local, 2, 0.9)

			if _fish_timer <= 0.0:
				# Match exact species of the attracted swimming fish if one swam up to the bobber!
				var claimed_id := ""
				var sc := get_tree().current_scene
				if sc != null and sc.has_method("claim_hooked_fish_species"):
					claimed_id = str(sc.call("claim_hooked_fish_species", global_position + _bobber_local))
				_active_catch = {}
				if not claimed_id.is_empty():
					for item in FISH_CATALOG:
						if str(item["id"]) == claimed_id:
							_active_catch = item
							break
				if _active_catch.is_empty():
					_active_catch = FISH_CATALOG[randi() % FISH_CATALOG.size()]

				var stm := get_node_or_null("/root/SceneTransitionManager")
				if stm != null:
					stm.add_land_pickup(str(_active_catch["id"]), int(_active_catch["val"]))
				elif hud_ref != null:
					hud_ref.add_coins(int(_active_catch["val"]))
				var am := get_node_or_null("/root/AudioManager")
				if am != null:
					am.play_sfx("catch", -6.5)
				_spawn_water_splash(_bobber_local, 10, 1.2)
				_spawn_water_ring(_bobber_local, 30.0)

				_fishing_state = FishState.CATCH_ARC
				_fish_stage_dur = 0.56
				_fish_timer = _fish_stage_dur
				_refresh_prompt()

		FishState.CATCH_ARC:
			var u_c := 1.0 - clampf(_fish_timer / maxf(0.01, _fish_stage_dur), 0.0, 1.0)
			if _anim_sprite != null:
				if u_c < 0.62:
					_anim_sprite.play(&"idle_up" if _cast_facing_up else &"fish_pull")
				else:
					_anim_sprite.flip_h = false
					_anim_sprite.play(&"fish_showoff")
				_anim_sprite.rotation = lerpf(_anim_sprite.rotation, 0.0, 0.28)
				_anim_sprite.position = Vector2.ZERO
			if _fish_timer <= 0.0:
				# Transition directly into triumphant overhead SHOW_OFF celebration pose (zero toast popup!)
				_fishing_state = FishState.SHOW_OFF
				_fish_stage_dur = 1.32
				_fish_timer = _fish_stage_dur
				_facing_up = false
				if _anim_sprite != null:
					_anim_sprite.flip_h = false
					_anim_sprite.rotation = 0.0
					_anim_sprite.play(&"fish_showoff")
				if shiba_ref != null and global_position.distance_to(shiba_ref.global_position) < 180.0:
					shiba_ref.trigger_pet_joy()
				_refresh_prompt()

		FishState.SHOW_OFF:
			var u_s := 1.0 - clampf(_fish_timer / maxf(0.01, _fish_stage_dur), 0.0, 1.0)
			if _anim_sprite != null:
				_anim_sprite.flip_h = false
				_anim_sprite.play(&"fish_showoff")
				# Cheerful landing hop & proud breathing bounce
				var hop_t := clampf(u_s / 0.28, 0.0, 1.0)
				var hop_y := -sin(hop_t * PI) * 6.0
				var stretch := 1.0 + sin(hop_t * PI) * 0.045
				_anim_sprite.position = Vector2(0.0, hop_y)
				_anim_sprite.rotation = sin(u_s * PI * 3.0) * 0.018 * (1.0 - u_s)
				_anim_sprite.scale = Vector2(_base_sprite_scale / sqrt(stretch), _base_sprite_scale * stretch)

			# Allow early exit after 0.38s if player starts walking or taps [E]
			if u_s > 0.30 and (interact_pressed or raw_move.length() > 0.45):
				_cancel_fishing()
				return
			if _fish_timer <= 0.0:
				_cancel_fishing()


func _update_animation(moving: bool, sprinting: bool, intent_dir: Vector2 = Vector2.ZERO) -> void:
	if _anim_sprite == null:
		return

	var dir_vec := intent_dir if intent_dir.length() > 0.1 else velocity
	if dir_vec.x > 0.08:
		_anim_sprite.flip_h = false
	elif dir_vec.x < -0.08:
		_anim_sprite.flip_h = true

	if moving or intent_dir.length() > 0.1:
		if dir_vec.y < -0.18:
			_facing_up = true
		elif dir_vec.y > 0.15 or (absf(dir_vec.y) <= 0.12 and absf(dir_vec.x) > 0.2):
			_facing_up = false

	if _is_swimming:
		var stroke_bob := sin(_breath_time * 6.0) * 2.4 if moving else sin(_breath_time * 3.0) * 1.6
		_anim_sprite.position = Vector2(0.0, 14.0 + stroke_bob)
		var lean := -0.24 if _anim_sprite.flip_h else 0.24
		var target_rot := lean * (1.15 if moving else 0.65)
		_anim_sprite.rotation = lerpf(_anim_sprite.rotation, target_rot, 0.2)
		_anim_sprite.speed_scale = 0.85 if moving else 0.45
		var swim_anim := &"walk_up" if _facing_up else &"walk_down"
		if _anim_sprite.animation != swim_anim or not _anim_sprite.is_playing():
			_anim_sprite.play(swim_anim)
		_anim_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
	elif moving:
		_anim_sprite.position = Vector2.ZERO
		_anim_sprite.rotation = lerpf(_anim_sprite.rotation, 0.0, 0.25)
		_anim_sprite.speed_scale = 1.35 if sprinting else 1.0
		var target_walk := &"walk_up" if _facing_up else &"walk_down"
		if _anim_sprite.animation != target_walk or not _anim_sprite.is_playing():
			var keep_f := _anim_sprite.frame
			_anim_sprite.play(target_walk)
			_anim_sprite.frame = keep_f % maxi(1, _anim_sprite.sprite_frames.get_frame_count(target_walk))
		_anim_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
	else:
		_anim_sprite.position = _anim_sprite.position.lerp(Vector2.ZERO, 0.3)
		_anim_sprite.rotation = lerpf(_anim_sprite.rotation, 0.0, 0.25)
		_anim_sprite.speed_scale = 1.0
		var target_idle := &"idle_up" if _facing_up else &"idle_down"
		if _anim_sprite.animation != target_idle:
			_anim_sprite.play(target_idle)
			_anim_sprite.frame = 0
		var breath := 1.0 + sin(_breath_time * 2.4) * 0.014
		_anim_sprite.scale = Vector2(_base_sprite_scale / sqrt(breath), _base_sprite_scale * breath)


func _handle_context_interact() -> void:
	if nearby_npc != null and is_instance_valid(nearby_npc) and nearby_npc.has_method("start_talk"):
		nearby_npc.start_talk()
		return

	# Defer to active TownZoneBuilder spot (tavern door, bank, notice board, sea dive) if player stands inside one
	var sc := get_tree().current_scene
	if sc != null and sc.has_method("has_active_interact_spot") and bool(sc.call("has_active_interact_spot")):
		return

	if _can_dive and not _is_diving:
		_perform_pier_dive()
		return

	if not active_portal_name.is_empty():
		if active_portal_cb.is_valid():
			active_portal_cb.call()
		elif hud_ref != null and hud_ref.has_method("show_zone_banner"):
			var msg := "暖呼呼的温泉，体力恢复！" if active_portal_name.contains("温泉") else ("室内：" + active_portal_name)
			hud_ref.show_zone_banner(msg)
		return

	# Waterside-ONLY fishing: strictly requires open water adjacent (ZERO flat-land fishing!)
	if try_start_fishing():
		return

	# Pet Shiba companion when standing near Shiba on dry land
	if shiba_ref != null and position.distance_to(shiba_ref.global_position) < 92.0:
		shiba_ref.trigger_pet_joy()


func _perform_pier_dive() -> void:
	_is_diving = true
	if _dive_prompt_sign != null:
		_dive_prompt_sign.visible = false
	if _anim_sprite != null:
		_anim_sprite.flip_h = false
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(self, "position", position + Vector2(54.0, 26.0), 0.28).set_ease(Tween.EASE_IN)
		tw.tween_property(_anim_sprite, "rotation", 0.65, 0.28)
		tw.tween_property(_anim_sprite, "position:y", -18.0, 0.14).set_ease(Tween.EASE_OUT)
	for i in range(10):
		_surf_splashes.append({
			"pos": Vector2(randf_range(12.0, 40.0), randf_range(-4.0, 8.0)),
			"vel": Vector2(randf_range(-35.0, 55.0), randf_range(-85.0, -35.0)),
			"life": 0.45
		})
	var stm := get_node_or_null("/root/SceneTransitionManager")
	if stm != null:
		stm.transition_to_underwater()


func _draw() -> void:
	if _is_sleeping:
		for i in range(3):
			var ph := fmod(_breath_time * 0.45 + float(i) * 0.33, 1.0)
			var zp := Vector2(18.0 + ph * 16.0, -34.0 - ph * 34.0)
			var za := sin(ph * PI) * 0.9
			draw_circle(zp, 2.5, Color(0.95, 0.97, 1.0, za))
	elif _is_swimming:
		var pulse := fmod(_breath_time * 1.15, 1.0)
		draw_set_transform(Vector2(0, -4), 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, 15.0 + pulse * 14.0, 0.0, TAU, 20, Color(0.92, 0.99, 1.0, (1.0 - pulse) * 0.65), 2.0)
		draw_arc(Vector2.ZERO, 12.0 + sin(_breath_time * 4.0) * 1.5, 0.0, TAU, 18, Color(0.75, 0.95, 0.98, 0.55), 1.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 16.0, Color(0.14, 0.14, 0.11, 0.28))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Expanding elliptical water ripple rings around bobber / splash points
	for r in _water_rings:
		var ru := clampf(float(r["age"]) / maxf(0.01, float(r["dur"])), 0.0, 1.0)
		var rad := lerpf(5.0, float(r["max_r"]), ru)
		var ra := (1.0 - ru) * 0.65
		draw_set_transform(r["pos"], 0.0, Vector2(1.0, 0.52))
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 20, Color(0.94, 0.99, 0.98, ra), 1.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Water splash droplets
	for sp in _surf_splashes:
		var a := clampf(float(sp["life"]) / 0.34, 0.0, 1.0)
		draw_circle(sp["pos"], 3.2, Color(0.14, 0.12, 0.11, 0.55 * a))
		draw_circle(sp["pos"], 2.3, Color(0.93, 0.99, 1.0, 0.90 * a))

	# 5-Stage Woodcut-Ink & Matte-Gouache Fishing Line, Bobber & Leaping Caught Fish!
	# (Notice: NO duplicate geometric brown stick rod — connects directly to the painted woodcut rod tip!)
	if _fishing_state != FishState.IDLE:
		var rod_tip := _get_active_rod_tip_local()
		if _anim_sprite != null and absf(_anim_sprite.rotation) > 0.001:
			rod_tip = rod_tip.rotated(_anim_sprite.rotation)

		match _fishing_state:
			FishState.CAST:
				var u := 1.0 - clampf(_fish_timer / maxf(0.01, _fish_stage_dur), 0.0, 1.0)
				var fly_u := smoothstep(0.16, 1.0, u)
				var fly_pos := rod_tip.lerp(_bobber_local, fly_u) + Vector2(0.0, -sin(fly_u * PI) * 44.0)
				_draw_catenary_line(rod_tip, fly_pos, 6.0 * (1.0 - fly_u))
				_draw_woodcut_bobber(fly_pos, false)

			FishState.WAIT:
				var bob := Vector2(sin(_breath_time * 1.9) * 1.4, sin(_breath_time * 3.1) * 2.2 + _nibble_offset)
				var bpos := _bobber_local + bob
				# Gentle ambient water ring under floating bobber
				draw_set_transform(_bobber_local + Vector2(0, 3), 0.0, Vector2(1.0, 0.50))
				draw_arc(Vector2.ZERO, 9.0 + sin(_breath_time * 3.1) * 2.2, 0.0, TAU, 16, Color(0.92, 0.98, 0.97, 0.42), 1.5)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				_draw_catenary_line(rod_tip, bpos + Vector2(0, -5.0), 18.0 - _nibble_offset * 1.4)
				_draw_woodcut_bobber(bpos, false)

			FishState.BITE:
				var jitter := Vector2(sin(_breath_time * 45.0) * 2.4, _nibble_offset)
				var bpos_b := _bobber_local + jitter
				# Taut snapping line + partially submerged churning bobber!
				_draw_catenary_line(rod_tip, bpos_b, 2.0)
				_draw_woodcut_bobber(bpos_b, true)

			FishState.PULL:
				var struggle_pos := _bobber_local + Vector2(sin(_breath_time * 52.0) * 4.0, cos(_breath_time * 46.0) * 2.2)
				# Razor-taut vibrating line under heavy tension + churning white water foam
				var vib := Vector2(0.0, sin(_breath_time * 75.0) * 1.6)
				_draw_catenary_line(rod_tip, struggle_pos, vib.y)
				draw_set_transform(struggle_pos, 0.0, Vector2(1.0, 0.52))
				draw_circle(Vector2.ZERO, 11.0, Color(0.94, 0.99, 0.98, 0.58))
				draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 16, Color(0.96, 1.0, 1.0, 0.78), 2.2)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			FishState.CATCH_ARC:
				var prog := 1.0 - clampf(_fish_timer / maxf(0.01, _fish_stage_dur), 0.0, 1.0)
				var hands_target := SHOWOFF_FISH_POS
				var fish_pos := _bobber_local.lerp(hands_target, prog) + Vector2(0.0, -sin(prog * PI) * 68.0)
				if prog < 0.58:
					_draw_catenary_line(rod_tip, fish_pos, 4.0)

			FishState.SHOW_OFF:
				pass


## Renders leaping fish (`CATCH_ARC`) and proudly held-up wriggling fish + warm woodcut starburst (`SHOW_OFF`)
## on top of `VisualSprite` so the protagonist's hood never occludes his prize!
func _draw_catch_overlay() -> void:
	if _fishing_state != FishState.CATCH_ARC and _fishing_state != FishState.SHOW_OFF:
		return

	var fid: String = str(_active_catch.get("id", "mackerel"))
	var ftex: Texture2D = _caught_fish_textures.get(fid, null)

	if _fishing_state == FishState.CATCH_ARC:
		var prog := 1.0 - clampf(_fish_timer / maxf(0.01, _fish_stage_dur), 0.0, 1.0)
		var fish_pos := _bobber_local.lerp(SHOWOFF_FISH_POS, prog) + Vector2(0.0, -sin(prog * PI) * 68.0)
		if ftex != null:
			var target_w := 48.0
			var fsc := (target_w / float(maxi(1, ftex.get_width()))) * lerpf(0.75, 1.0, prog)
			var fsz := Vector2(float(ftex.get_width()), float(ftex.get_height())) * fsc
			var tangent := (SHOWOFF_FISH_POS - _bobber_local) + Vector2(0.0, -cos(prog * PI) * PI * 68.0)
			var rot := lerpf(tangent.angle(), 0.0, smoothstep(0.65, 1.0, prog))
			var flip_y := -1.0 if (cos(rot) < 0.0 and prog < 0.72) else 1.0
			_catch_fx_overlay.draw_set_transform(fish_pos, rot, Vector2(1.0, flip_y))
			_catch_fx_overlay.draw_texture_rect(ftex, Rect2(-fsz * 0.5, fsz), false)
			_catch_fx_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	# FishState.SHOW_OFF: Held proudly across both raised palms with warm woodcut gleam & lively tail-wriggle!
	var u_s := 1.0 - clampf(_fish_timer / maxf(0.01, _fish_stage_dur), 0.0, 1.0)
	var fade := clampf((1.0 - u_s) / 0.15, 0.0, 1.0)
	var anim_off := _anim_sprite.position if _anim_sprite != null else Vector2.ZERO
	var hold_pos := SHOWOFF_FISH_POS + anim_off

	# Subtle warm fish-oil amber (#F4B844) & ivory woodcut celebratory rays behind the raised fish
	var ray_alpha := sin(clampf(u_s * 1.25, 0.0, 1.0) * PI) * 0.52
	if ray_alpha > 0.02:
		_catch_fx_overlay.draw_circle(hold_pos, 24.0, Color(0.98, 0.82, 0.36, ray_alpha * 0.34))
		for ri in range(8):
			var rang := float(ri) * (TAU / 8.0) + u_s * 0.45
			var r0 := 19.0 + (ri % 2) * 3.0
			var r1 := (31.0 if ri % 2 == 0 else 25.0) + sin(u_s * PI) * 4.0
			var dir := Vector2.RIGHT.rotated(rang)
			_catch_fx_overlay.draw_line(hold_pos + dir * r0, hold_pos + dir * r1, Color(0.14, 0.12, 0.11, ray_alpha * 0.65), 3.0)
			_catch_fx_overlay.draw_line(hold_pos + dir * r0, hold_pos + dir * r1, Color(1.0, 0.91, 0.62, ray_alpha), 1.6)

	if ftex != null:
		var target_hold_w := 49.0
		var base_sc := target_hold_w / float(maxi(1, ftex.get_width()))
		var pop := 1.0 + sin(clampf(u_s / 0.22, 0.0, 1.0) * PI) * 0.14
		var wriggle_decay := clampf(1.15 - u_s * 0.75, 0.35, 1.0)
		var wriggle_rot := sin(_breath_time * 24.0) * 0.095 * wriggle_decay
		var flop_sx := 1.0 + cos(_breath_time * 24.0) * 0.05 * wriggle_decay
		var fsz2 := Vector2(float(ftex.get_width()), float(ftex.get_height())) * base_sc * pop
		_catch_fx_overlay.draw_set_transform(hold_pos, wriggle_rot, Vector2(flop_sx, 1.0))
		_catch_fx_overlay.draw_texture_rect(ftex, Rect2(-fsz2 * 0.5, fsz2), false, Color(1.0, 1.0, 1.0, fade))
		_catch_fx_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_catenary_line(p0: Vector2, p1: Vector2, sag_px: float) -> void:
	var pts := PackedVector2Array()
	var steps := 12
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var pt := p0.lerp(p1, t)
		pt.y += sin(t * PI) * sag_px
		pts.append(pt)
	# Subtle dark charcoal-ink under-stroke + crisp delicate aged-ivory fishing line on top
	draw_polyline(pts, Color(0.14, 0.12, 0.11, 0.36), 1.5, true)
	draw_polyline(pts, Color(0.96, 0.94, 0.88, 0.86), 0.9, true)


func _draw_woodcut_bobber(pos: Vector2, submerged: bool) -> void:
	if submerged:
		draw_set_transform(pos, 0.0, Vector2(1.0, 0.52))
		draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 16, Color(0.95, 0.99, 0.98, 0.85), 2.2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(pos + Vector2(0, -1.5), 4.2, INK)
		draw_circle(pos + Vector2(0, -1.5), 3.0, Color(0.72, 0.29, 0.22, 0.85))
		return

	# Hand-inked #231F1D outline + coral-red top (#B84A39) & fishbone-ivory bottom (#E5DAC3) + wooden stem
	draw_line(pos + Vector2(0, -9.5), pos + Vector2(0, -4.5), INK, 2.4)
	draw_circle(pos, 6.2, INK)
	draw_circle(pos + Vector2(0, 1.0), 4.6, Color(0.90, 0.85, 0.76))
	draw_circle(pos + Vector2(0, -1.6), 4.4, Color(0.74, 0.29, 0.23))
	draw_circle(pos + Vector2(-1.4, -2.6), 1.4, Color(0.98, 0.93, 0.82, 0.85))

extends CharacterBody2D
class_name TownNPC

## Multi-Directional Living Town NPC (CharacterBody2D with MOTION_MODE_FLOATING):
## - True 8-direction locomotion using canonical right-facing `walk_down` (4 frames) & `walk_up` (4 frames)
##   + `idle_down` & `idle_up` (NEVER walks backwards up piers, bridges, or stairs!)
## - Canonical rule: unflipped (`flip_h = false`) faces RIGHT (+X), flipped (`flip_h = true`) faces LEFT (-X)
## - Turns naturally in 2D (including turning to back-view `idle_up` when player greets from north!)

const STM := preload("res://scripts/SceneTransitionManager.gd")

@export var npc_id: String = "programmer"
@export var display_name: String = "程序员 · 阿码"
@export var dialogue_lines: Array = []
@export var target_height_px: float = 96.0
@export var walk_speed: float = 54.0

var patrol_points: Array[Vector2] = []
var _wp_idx: int = 0
var _pause_timer: float = 1.4
var _is_walking: bool = false
var _facing_up: bool = false
var _walk_phase: float = 0.0
var _stuck_timer: float = 0.0
var _last_pos: Vector2 = Vector2.ZERO

var _sprite: Sprite2D
var _idle_down_tex: Texture2D = null
var _idle_up_tex: Texture2D = null
var _frames_down: Array[Texture2D] = []
var _frames_up: Array[Texture2D] = []
# Exposed alias for QA frame-count check
var _frames: Array[Texture2D] = []

var _base_scale: float = 0.19
var _breath_time: float = 0.0
var _prompt_lbl: Label
var _player_nearby: Node2D = null


func setup(id: String, npc_name: String, theme_sprite_path: String, lines: Array, waypoints: Array = [], _walk_frame_paths: Array = []) -> void:
	npc_id = id
	display_name = npc_name
	dialogue_lines = lines
	_frames_down.clear()
	_frames_up.clear()
	_frames.clear()
	_idle_down_tex = null
	_idle_up_tex = null

	var active_theme := preload("res://scripts/ArtTheme.gd").get_active()
	var dset: Dictionary = active_theme.get_npc_directional_set(id) if (active_theme != null and active_theme.has_method("get_npc_directional_set")) else {}

	if dset.has("idle_down"):
		_idle_down_tex = STM.load_tex(str(dset["idle_down"]))
	if _idle_down_tex == null and not theme_sprite_path.is_empty():
		_idle_down_tex = STM.load_tex(theme_sprite_path)

	if dset.has("idle_up"):
		_idle_up_tex = STM.load_tex(str(dset["idle_up"]))
	if _idle_up_tex == null:
		_idle_up_tex = _idle_down_tex

	for wp in dset.get("walk_down", []):
		var wtex := STM.load_tex(str(wp))
		if wtex != null:
			_frames_down.append(wtex)

	for wp_u in dset.get("walk_up", []):
		var wutex := STM.load_tex(str(wp_u))
		if wutex != null:
			_frames_up.append(wutex)

	if _frames_down.is_empty() and _idle_down_tex != null:
		_frames_down.append(_idle_down_tex)
	if _frames_up.is_empty():
		_frames_up = _frames_down.duplicate()

	_frames = _frames_down

	patrol_points.clear()
	for wp in waypoints:
		if wp is Vector2:
			patrol_points.append(wp)


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 16
	collision_mask = 1
	_breath_time = randf_range(0.0, TAU)
	_walk_phase = randf_range(0.0, 4.0)
	_pause_timer = randf_range(0.5, 1.5)
	_last_pos = global_position
	if patrol_points.size() >= 2 and global_position.distance_to(patrol_points[0]) < 16.0:
		_wp_idx = 1

	var shadow := Sprite2D.new()
	shadow.name = "ContactShadow"
	shadow.texture = _make_shadow_tex()
	shadow.position = Vector2(0.0, -1.0)
	shadow.scale = Vector2(0.68, 0.45)
	shadow.z_index = -1
	add_child(shadow)

	if _idle_down_tex != null:
		_base_scale = target_height_px / 520.0
		_sprite = Sprite2D.new()
		_sprite.name = "NPCSprite"
		_sprite.texture = _idle_down_tex
		_sprite.centered = true
		_sprite.offset = Vector2(0.0, -289.0)
		_sprite.scale = Vector2(_base_scale, _base_scale)
		add_child(_sprite)

		# Face initial patrol waypoint right on spawn
		if patrol_points.size() > _wp_idx:
			_apply_facing_vector(patrol_points[_wp_idx] - global_position)
			_show_idle_pose()

	var cs := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 8.0
	cap.height = 20.0
	cs.shape = cap
	cs.rotation = PI * 0.5
	cs.position = Vector2(0.0, -3.0)
	add_child(cs)

	var talk_area := Area2D.new()
	talk_area.name = "TalkZone"
	talk_area.collision_layer = 8
	talk_area.collision_mask = 2
	var tcs := CollisionShape2D.new()
	var tc := CircleShape2D.new()
	tc.radius = 96.0
	tcs.shape = tc
	talk_area.add_child(tcs)
	talk_area.body_entered.connect(func(b: Node2D) -> void:
		if b.has_method("set_nearby_npc"):
			_player_nearby = b
			b.set_nearby_npc(self)
			if _prompt_lbl != null:
				_prompt_lbl.visible = true
			_face_player(b)
			_show_idle_pose()
	)
	talk_area.body_exited.connect(func(b: Node2D) -> void:
		if b == _player_nearby:
			_player_nearby = null
			if b.has_method("set_nearby_npc"):
				b.set_nearby_npc(null)
			if _prompt_lbl != null:
				_prompt_lbl.visible = false
			_show_idle_pose()
	)
	add_child(talk_area)

	_prompt_lbl = Label.new()
	_prompt_lbl.text = "[E] " + display_name
	_prompt_lbl.position = Vector2(-95, -target_height_px - 32.0)
	_prompt_lbl.size = Vector2(190, 24)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 13)
	_prompt_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.86))
	_prompt_lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.12, 0.08))
	_prompt_lbl.add_theme_constant_override("outline_size", 4)
	_prompt_lbl.visible = false
	add_child(_prompt_lbl)


## Canonical facing: all directional sprites face RIGHT (+X) when flip_h == false, LEFT (-X) when flip_h == true!
func _apply_facing_vector(vec: Vector2) -> void:
	if _sprite == null or vec.length() < 1.0:
		return
	var d := vec.normalized()
	if d.x > 0.10:
		_sprite.flip_h = false
	elif d.x < -0.10:
		_sprite.flip_h = true

	if d.y < -0.22:
		_facing_up = true
	elif d.y > 0.16 or (absf(d.y) <= 0.14 and absf(d.x) > 0.20):
		_facing_up = false


func _face_player(p: Node2D) -> void:
	if _sprite == null or p == null:
		return
	var diff := p.global_position - global_position
	if diff.x > 6.0:
		_sprite.flip_h = false
	elif diff.x < -6.0:
		_sprite.flip_h = true
	_facing_up = (diff.y < -22.0 and absf(diff.y) > absf(diff.x) * 0.65)


func _show_idle_pose() -> void:
	if _sprite == null:
		return
	var target_tex := _idle_up_tex if (_facing_up and _idle_up_tex != null) else _idle_down_tex
	if target_tex != null and _sprite.texture != target_tex:
		_sprite.texture = target_tex


func _physics_process(delta: float) -> void:
	_breath_time += delta

	var dm := get_node_or_null("/root/DialogueManager")
	var talking := dm != null and bool(dm.is_active) and _player_nearby != null

	if _player_nearby != null or talking:
		velocity = Vector2.ZERO
		_is_walking = false
		if _player_nearby != null:
			_face_player(_player_nearby)
		_animate_sprite(delta, false)
		return

	if patrol_points.size() >= 2:
		if _pause_timer > 0.0:
			_pause_timer -= delta
			velocity = Vector2.ZERO
			_is_walking = false
		else:
			var target := patrol_points[_wp_idx]
			var to_target := target - global_position
			if to_target.length() <= 10.0:
				_wp_idx = (_wp_idx + 1) % patrol_points.size()
				_pause_timer = randf_range(1.6, 3.4)
				velocity = Vector2.ZERO
				_is_walking = false
				_stuck_timer = 0.0
			else:
				var dir := to_target.normalized()
				velocity = dir * walk_speed
				_is_walking = true
				_apply_facing_vector(dir)
				move_and_slide()

				if global_position.distance_to(_last_pos) < 0.35:
					_stuck_timer += delta
					if _stuck_timer > 1.2:
						_wp_idx = (_wp_idx + 1) % patrol_points.size()
						_pause_timer = randf_range(1.0, 2.0)
						_stuck_timer = 0.0
				else:
					_stuck_timer = 0.0
				_last_pos = global_position
	else:
		velocity = Vector2.ZERO
		_is_walking = false

	_animate_sprite(delta, _is_walking)


func _animate_sprite(delta: float, walking: bool) -> void:
	if _sprite == null:
		return
	var active_set := _frames_up if _facing_up else _frames_down
	if walking and active_set.size() >= 2:
		_walk_phase += delta * (7.2 * (walk_speed / 54.0))
		var idx := posmod(int(floor(_walk_phase)), active_set.size())
		if _sprite.texture != active_set[idx]:
			_sprite.texture = active_set[idx]
		_sprite.position.y = 0.0
		_sprite.rotation = 0.0
		_sprite.scale = Vector2(_base_scale, _base_scale)
	else:
		_show_idle_pose()
		_sprite.position.y = lerpf(_sprite.position.y, 0.0, minf(1.0, delta * 10.0))
		_sprite.rotation = lerpf(_sprite.rotation, 0.0, minf(1.0, delta * 10.0))
		var breath := 1.012 + sin(_breath_time * 2.4) * 0.014
		_sprite.scale = Vector2(_base_scale / sqrt(breath), _base_scale * breath)


func start_talk() -> void:
	var dm := get_node_or_null("/root/DialogueManager")
	if dm != null and not dm.is_active and _idle_down_tex != null:
		if _player_nearby != null:
			_face_player(_player_nearby)
		_show_idle_pose()
		var pitch := 1.04
		match npc_id:
			"fishmonger":
				pitch = 0.86
			"noodle_boss", "captain":
				pitch = 0.76
			"michelin_critic":
				pitch = 0.82
			"florist", "artist":
				pitch = 1.24
			"doctor":
				pitch = 1.08
		dm.start_dialogue(display_name, _idle_down_tex, dialogue_lines, pitch)


static var _cached_shadow: Texture2D = null

static func _make_shadow_tex() -> Texture2D:
	if _cached_shadow != null:
		return _cached_shadow
	var w := 64
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var nx := (float(x) - float(w) * 0.5) / (float(w) * 0.5)
			var ny := (float(y) - float(h) * 0.5) / (float(h) * 0.5)
			var d := sqrt(nx * nx + ny * ny)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * 0.36
			img.set_pixel(x, y, Color(0.08, 0.09, 0.12, a))
	_cached_shadow = ImageTexture.create_from_image(img)
	return _cached_shadow

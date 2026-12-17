extends CharacterBody2D
class_name ShibaFollower2D

## Woodcut-Ink & Matte-Gouache Multi-Directional Black Shiba Inu (黑柴) Companion:
## - True 8-direction locomotion (`idle_down`, `idle_up`, `walk_down` 4-frame trot, `walk_up` 4-frame back trot)
## - Canonical facing: unflipped (`flip_h = false`) faces RIGHT (+X), flipped (`flip_h = true`) faces LEFT (-X)
## - Natural knee/shin puppy scale (`TARGET_HEIGHT_PX = 34.0`, ~46% of protagonist's 73.5px human body height)
## - Hysteresis follow distance (start > 64px, stop < 38px) prevents jittering at the player's feet

@export var target_path: NodePath
@export var start_follow_dist: float = 64.0
@export var stop_follow_dist: float = 38.0
@export var move_speed: float = 178.0
@export var iso_y_scale: float = 0.7

const WALK_FPS := 8.8
const TARGET_HEIGHT_PX := 34.0
const BAKED_DOG_HEIGHT_PX := 248.0

var _target: Node2D
var world_bounds: Rect2 = Rect2(48.0, 175.0, 1197.0, 520.0)
var _anim_sprite: AnimatedSprite2D
var _swim_mat: ShaderMaterial
var _is_following: bool = false
var _is_swimming: bool = false
var _is_sleeping: bool = false
var _facing_up: bool = false
var _using_theme_shiba: bool = false
var _base_scale: float = TARGET_HEIGHT_PX / BAKED_DOG_HEIGHT_PX
var _paws_offset_y: float = -148.0
var _joy_timer: float = 0.0
var _breath_time: float = 0.0


func set_target(node: Node2D) -> void:
	_target = node


func trigger_pet_joy() -> void:
	_joy_timer = 1.15


func get_rendered_height_px() -> float:
	return BAKED_DOG_HEIGHT_PX * _base_scale


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	if not target_path.is_empty():
		_target = get_node_or_null(target_path)

	var col := CollisionShape2D.new()
	col.name = "PawsCollider"
	var cap := CapsuleShape2D.new()
	cap.radius = 4.5
	cap.height = 14.0
	col.shape = cap
	col.rotation = PI * 0.5
	col.position = Vector2(0.0, -2.0)
	add_child(col)

	_setup_animated_sprite()


func _setup_animated_sprite() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")

	for aname in [&"idle_down", &"idle_up", &"idle"]:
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
	var sset: Dictionary = theme_res.get_shiba_directional_set() if (theme_res != null and theme_res.has_method("get_shiba_directional_set")) else {}
	var sleep_paths: Array = sset.get("sleep", [])
	for i in range(4):
		var spath: String = str(sleep_paths[i]) if i < sleep_paths.size() else ("res://assets/sprites/sleep/shiba_sleep_%d.png" % i)
		var stex := stm_script.load_tex(spath)
		if stex == null:
			stex = stm_script.load_tex("res://assets/sprites/sleep/shiba_sleep_%d.png" % i)
		if stex != null:
			frames.add_frame(&"sleep", stex)

	var idle_d := stm_script.load_tex(str(sset.get("idle_down", "")))
	var idle_u := stm_script.load_tex(str(sset.get("idle_up", "")))

	if idle_d != null:
		_using_theme_shiba = true
		_base_scale = TARGET_HEIGHT_PX / BAKED_DOG_HEIGHT_PX
		_paws_offset_y = -148.0 # 320x320 paws at y=308
		frames.add_frame(&"idle_down", idle_d)
		frames.add_frame(&"idle", idle_d)
		frames.add_frame(&"idle_up", idle_u if idle_u != null else idle_d)

		for wp in sset.get("walk_down", []):
			var wt := stm_script.load_tex(str(wp))
			if wt != null:
				frames.add_frame(&"walk_down", wt)
				frames.add_frame(&"walk", wt)
		for wpu in sset.get("walk_up", []):
			var wut := stm_script.load_tex(str(wpu))
			if wut != null:
				frames.add_frame(&"walk_up", wut)

	_anim_sprite = AnimatedSprite2D.new()
	_anim_sprite.name = "ShibaSprite"
	_anim_sprite.sprite_frames = frames
	_anim_sprite.centered = true
	_anim_sprite.offset = Vector2(0.0, _paws_offset_y)
	_anim_sprite.scale = Vector2(_base_scale, _base_scale)
	_anim_sprite.flip_h = false
	var swim_shader := load("res://shaders/swim_waterline_2d.gdshader") as Shader
	if swim_shader != null:
		_swim_mat = ShaderMaterial.new()
		_swim_mat.shader = swim_shader
		_swim_mat.set_shader_parameter("waterline_uv_y", 1.0)
		_anim_sprite.material = _swim_mat
	_anim_sprite.play(&"idle_down")
	add_child(_anim_sprite)


func set_swimming(active: bool) -> void:
	if _is_swimming == active:
		return
	_is_swimming = active
	if _swim_mat != null:
		_swim_mat.set_shader_parameter("waterline_uv_y", 0.62 if active else 1.0)
	queue_redraw()


func start_sleep(bed_pos: Vector2) -> void:
	_is_sleeping = true
	velocity = Vector2.ZERO
	global_position = bed_pos
	if _anim_sprite != null:
		_anim_sprite.flip_h = false
		_anim_sprite.offset = Vector2.ZERO
		_anim_sprite.position = Vector2.ZERO
		_anim_sprite.rotation = 0.0
		_anim_sprite.scale = Vector2(0.155, 0.155)
		_anim_sprite.play(&"sleep")
	queue_redraw()


func stop_sleep(wake_pos: Vector2) -> void:
	_is_sleeping = false
	global_position = wake_pos
	if _anim_sprite != null:
		_anim_sprite.offset = Vector2(0.0, _paws_offset_y)
		_anim_sprite.position = Vector2.ZERO
		_anim_sprite.rotation = 0.0
		_anim_sprite.scale = Vector2(_base_scale, _base_scale)
		_anim_sprite.play(&"idle_down")
	queue_redraw()


func _physics_process(delta: float) -> void:
	_breath_time += delta
	if _joy_timer > 0.0:
		_joy_timer = maxf(0.0, _joy_timer - delta)

	if _is_sleeping:
		queue_redraw()
		return

	var desired_vel := Vector2.ZERO
	if _target != null:
		var to_owner := _target.global_position - global_position
		var dist := to_owner.length()

		if not _is_following and dist > start_follow_dist:
			_is_following = true
		elif _is_following and dist < stop_follow_dist:
			_is_following = false

		if _is_following and dist > 1.0:
			var dir := to_owner.normalized()
			var rate := move_speed * (1.35 if dist > 170.0 else 1.0)
			desired_vel = Vector2(dir.x * rate, dir.y * rate * iso_y_scale)

	velocity = velocity.lerp(desired_vel, 1.0 - exp(-12.0 * delta))
	if not _is_following and velocity.length() < 5.0:
		velocity = Vector2.ZERO

	move_and_slide()

	position.x = clampf(position.x, world_bounds.position.x, world_bounds.position.x + world_bounds.size.x)
	position.y = clampf(position.y, world_bounds.position.y, world_bounds.position.y + world_bounds.size.y)

	_update_animation()
	queue_redraw()


func _update_animation() -> void:
	if _anim_sprite == null:
		return

	var moving := velocity.length() > 10.0

	# Canonical right-facing convention: unflipped = RIGHT (+X), flip_h = LEFT (-X)
	if moving:
		if velocity.x > 6.0:
			_anim_sprite.flip_h = false
		elif velocity.x < -6.0:
			_anim_sprite.flip_h = true

		if velocity.y < -12.0:
			_facing_up = true
		elif velocity.y > 10.0 or (absf(velocity.y) <= 8.0 and absf(velocity.x) > 12.0):
			_facing_up = false
	elif _target != null:
		var diff := _target.global_position - global_position
		if diff.x > 16.0:
			_anim_sprite.flip_h = false
		elif diff.x < -16.0:
			_anim_sprite.flip_h = true
		if diff.y < -28.0 and absf(diff.y) > absf(diff.x) * 0.8:
			_facing_up = true
		elif diff.y > 20.0:
			_facing_up = false

	var joy_hop := absf(sin(_joy_timer * 12.0)) * 6.0 if _joy_timer > 0.0 else 0.0
	if _is_swimming:
		var paddle_bob := sin(_breath_time * 7.0) * 2.0
		_anim_sprite.position = Vector2(0.0, 9.0 + paddle_bob - joy_hop)
		_anim_sprite.rotation = lerpf(_anim_sprite.rotation, -0.12 if _anim_sprite.flip_h else 0.12, 0.2)
		_anim_sprite.speed_scale = 1.15 if moving else 0.75
		var swim_anim := &"walk_up" if _facing_up else &"walk_down"
		if _anim_sprite.animation != swim_anim or not _anim_sprite.is_playing():
			_anim_sprite.play(swim_anim)
		_anim_sprite.scale = Vector2(_base_scale, _base_scale)
	elif moving:
		_anim_sprite.position = Vector2(0.0, -joy_hop)
		_anim_sprite.rotation = lerpf(_anim_sprite.rotation, 0.0, 0.25)
		_anim_sprite.speed_scale = 1.0
		var walk_anim := &"walk_up" if _facing_up else &"walk_down"
		if _anim_sprite.animation != walk_anim or not _anim_sprite.is_playing():
			var kf := _anim_sprite.frame
			_anim_sprite.play(walk_anim)
			_anim_sprite.frame = kf % maxi(1, _anim_sprite.sprite_frames.get_frame_count(walk_anim))
		_anim_sprite.scale = Vector2(_base_scale, _base_scale)
	else:
		_anim_sprite.position = Vector2(0.0, -joy_hop)
		_anim_sprite.rotation = lerpf(_anim_sprite.rotation, 0.0, 0.25)
		_anim_sprite.speed_scale = 1.0
		var idle_anim := &"idle_up" if _facing_up else &"idle_down"
		if _anim_sprite.animation != idle_anim:
			_anim_sprite.play(idle_anim)
			_anim_sprite.frame = 0
		var breath := 1.0 + sin(_breath_time * 3.0) * 0.016
		_anim_sprite.scale = Vector2(_base_scale / sqrt(breath), _base_scale * breath)


func _draw() -> void:
	if _is_sleeping:
		for i in range(2):
			var ph := fmod(_breath_time * 0.5 + float(i) * 0.5, 1.0)
			draw_circle(Vector2(7.0 + ph * 8.0, -12.0 - ph * 16.0), 1.7, Color(0.95, 0.97, 1.0, sin(ph * PI) * 0.85))
	elif _is_swimming:
		var pulse := fmod(_breath_time * 1.25, 1.0)
		draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.44))
		draw_arc(Vector2.ZERO, 8.0 + pulse * 7.0, 0.0, TAU, 16, Color(0.92, 0.99, 1.0, (1.0 - pulse) * 0.6), 1.6)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 10.5, Color(0.14, 0.14, 0.11, 0.26))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _joy_timer > 0.0:
		var lift := (1.15 - _joy_timer) * 20.0
		var a := clampf(_joy_timer * 1.4, 0.0, 1.0)
		var hc := Vector2(0, -37.0 - lift)
		var heart_col := Color(0.95, 0.36, 0.42, a)
		draw_circle(hc + Vector2(-3.0, 0), 3.4, heart_col)
		draw_circle(hc + Vector2(3.0, 0), 3.4, heart_col)
		draw_colored_polygon(PackedVector2Array([hc + Vector2(-6.2, 1.1), hc + Vector2(6.2, 1.1), hc + Vector2(0, 8.2)]), heart_col)

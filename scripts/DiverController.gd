extends CharacterBody2D
class_name DiverController

## Side-scrolling underwater diver controller:
## - 360-degree swimming with fluid water drag & flip_h
## - 5 sliced frames: swim, aim, thrust, flashlight, cling
## - Harpoon attack (Left Click / J), Flashlight stun cone (Right Click / F), Ride & Surface interact (E)
## - O2 consumption with emergency surfacing on depletion

const STM := preload("res://scripts/SceneTransitionManager.gd")

@export var swim_speed: float = 235.0
@export var o2_drain_normal: float = 2.0
@export var o2_drain_riding: float = 4.4

var o2: float = 100.0
var max_o2: float = 100.0
var session_catches: Dictionary = {}
var hud_ref: CanvasLayer
var world_ref: Node2D

var _sprite: Sprite2D
var _textures: Array[Texture2D] = []
var _facing: int = 1 # 1=right, -1=left

# Combat & Tool states
var _attack_timer: float = 0.0 # >0 during aim+thrust
var _attack_cooldown: float = 0.0
var _is_flashlight_on: bool = false
var _harpoon_hitbox: Area2D
var _flashlight_cone: Area2D
var _cone_sprite: Sprite2D

# Riding & Surface states
var _is_riding: bool = false
var _ride_target: Node2D = null
var _ride_offset: Vector2 = Vector2(0.0, -32.0)
var _nearby_stunned_rare: Node2D = null
var _in_surface_zone: bool = false
var _surfacing: bool = false

var _prompt_lbl: Label
var _bubbles: Array[Dictionary] = []
var _bubble_spawn_acc: float = 0.0
var _swim_sfx_timer: float = 0.0
var _invuln_timer: float = 0.0


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	var col := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 16.0
	cap.height = 46.0
	col.shape = cap
	col.rotation = PI * 0.5
	add_child(col)

	for path in [
		"res://assets/underwater/sliced/diver_0_swim.png",
		"res://assets/underwater/sliced/diver_1_aim.png",
		"res://assets/underwater/sliced/diver_2_thrust.png",
		"res://assets/underwater/sliced/diver_3_flashlight.png",
		"res://assets/underwater/sliced/diver_4_cling.png"
	]:
		_textures.append(STM.load_tex(path))

	_sprite = Sprite2D.new()
	_sprite.texture = _textures[0]
	_sprite.scale = Vector2(0.56, 0.56)
	add_child(_sprite)

	_setup_tools()

	_prompt_lbl = Label.new()
	_prompt_lbl.position = Vector2(-68, -68)
	_prompt_lbl.size = Vector2(136, 24)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 14)
	_prompt_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.85))
	_prompt_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.16, 0.24))
	_prompt_lbl.add_theme_constant_override("outline_size", 4)
	_prompt_lbl.visible = false
	add_child(_prompt_lbl)

	# Entry dive momentum from top-left pier
	velocity = Vector2(95.0, 210.0)
	_spawn_bubbles(8)


func _setup_tools() -> void:
	# Harpoon thrust hitbox
	_harpoon_hitbox = Area2D.new()
	_harpoon_hitbox.name = "HarpoonHitbox"
	_harpoon_hitbox.collision_layer = 16
	_harpoon_hitbox.collision_mask = 32 | 64 # 32=NormalFish, 64=RareFish
	_harpoon_hitbox.monitoring = false
	var h_col := CollisionShape2D.new()
	var h_rect := RectangleShape2D.new()
	h_rect.size = Vector2(76.0, 32.0)
	h_col.shape = h_rect
	h_col.position = Vector2(56.0, 4.0)
	_harpoon_hitbox.add_child(h_col)
	_harpoon_hitbox.area_entered.connect(_on_harpoon_area_hit)
	add_child(_harpoon_hitbox)

	# Flashlight cone Area2D + sprite
	_flashlight_cone = Area2D.new()
	_flashlight_cone.name = "FlashlightCone"
	_flashlight_cone.collision_layer = 16
	_flashlight_cone.collision_mask = 64 # RareFish
	_flashlight_cone.monitoring = false
	var f_col := CollisionPolygon2D.new()
	f_col.polygon = PackedVector2Array([
		Vector2(28, 6), Vector2(235, -76), Vector2(245, 0), Vector2(235, 76)
	])
	_flashlight_cone.add_child(f_col)

	var cone_tex: Texture2D = STM.load_tex("res://assets/underwater/sliced/light_cone.png")
	if cone_tex != null:
		_cone_sprite = Sprite2D.new()
		_cone_sprite.texture = cone_tex
		_cone_sprite.centered = false
		_cone_sprite.position = Vector2(24, -64)
		_cone_sprite.scale = Vector2(1.05, 0.62)
		_cone_sprite.modulate = Color(1.0, 0.96, 0.78, 0.68)
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_cone_sprite.material = add_mat
		_flashlight_cone.add_child(_cone_sprite)
	add_child(_flashlight_cone)


func _physics_process(delta: float) -> void:
	if _surfacing:
		return

	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)

	# Update bubbles
	for i in range(_bubbles.size() - 1, -1, -1):
		_bubbles[i]["life"] -= delta
		_bubbles[i]["pos"].y -= _bubbles[i]["speed"] * delta
		_bubbles[i]["pos"].x += sin(Time.get_ticks_msec() * 0.008 + _bubbles[i]["phase"]) * 18.0 * delta
		if _bubbles[i]["life"] <= 0.0:
			_bubbles.remove_at(i)

	# Drain O2
	var drain := o2_drain_riding if _is_riding else o2_drain_normal
	o2 = maxf(0.0, o2 - drain * delta)
	if hud_ref != null:
		hud_ref.set_o2(o2 / max_o2)
	if o2 <= 0.0:
		_trigger_surface(true)
		return

	# Riding mode
	if _is_riding and _ride_target != null and is_instance_valid(_ride_target):
		_process_riding(delta)
		_update_prompt()
		queue_redraw()
		return

	# Normal swimming mode
	var input_dir := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	)
	if input_dir.length() > 0.0:
		input_dir = input_dir.normalized()

	var desired := input_dir * swim_speed
	velocity = velocity.lerp(desired, 1.0 - exp(-6.5 * delta))
	if input_dir == Vector2.ZERO and velocity.length() < 4.0:
		velocity = Vector2.ZERO

	move_and_slide()
	position.x = clampf(position.x, 42.0, 1236.0)
	position.y = clampf(position.y, 76.0, 675.0)

	if velocity.length() > 35.0:
		_bubble_spawn_acc += delta
		if _bubble_spawn_acc >= 0.14:
			_bubble_spawn_acc = 0.0
			_spawn_bubbles(1)
		_swim_sfx_timer -= delta
		if _swim_sfx_timer <= 0.0:
			_swim_sfx_timer = 0.42
			var am := get_node_or_null("/root/AudioManager")
			if am != null:
				am.play_swim_stroke()

	# Facing
	if input_dir.x > 0.1:
		_facing = 1
	elif input_dir.x < -0.1:
		_facing = -1
	_sprite.flip_h = (_facing < 0)
	_harpoon_hitbox.scale.x = float(_facing)
	_flashlight_cone.scale.x = float(_facing)

	# Harpoon attack
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
		if _attack_timer > 0.17:
			_sprite.texture = _textures[1] # Aim
			_harpoon_hitbox.monitoring = false
		elif _attack_timer > 0.02:
			_sprite.texture = _textures[2] # Thrust
			_harpoon_hitbox.monitoring = true
		else:
			_harpoon_hitbox.monitoring = false
	else:
		_harpoon_hitbox.monitoring = false

	if Input.is_action_just_pressed("harpoon_attack") and _attack_cooldown <= 0.0:
		_attack_timer = 0.25
		_attack_cooldown = 0.34
		_spawn_bubbles(3)
		var am := get_node_or_null("/root/AudioManager")
		if am != null:
			am.play_sfx("harpoon")

	# Flashlight hold
	_is_flashlight_on = Input.is_action_pressed("flashlight_hold") and _attack_timer <= 0.0
	_flashlight_cone.monitoring = _is_flashlight_on
	_flashlight_cone.visible = _is_flashlight_on

	if _attack_timer <= 0.0:
		_sprite.texture = _textures[3] if _is_flashlight_on else _textures[0]

	# Gentle swim pitch tilt
	var target_rot := clampf(velocity.y * 0.0012 * _facing, -0.26, 0.26)
	_sprite.rotation = lerpf(_sprite.rotation, target_rot, 0.18)

	# Context [E] interact: Mount stunned rare fish OR surface at top pier light
	if Input.is_action_just_pressed("interact"):
		if _nearby_stunned_rare != null and is_instance_valid(_nearby_stunned_rare):
			if _nearby_stunned_rare.has_method("try_mount") and _nearby_stunned_rare.try_mount(self):
				return
		if _in_surface_zone:
			_trigger_surface(false)
			return

	# Auto-surface if swimming strongly up past top surface inside exit zone
	if _in_surface_zone and position.y < 86.0 and input_dir.y < -0.5:
		_trigger_surface(false)
		return

	_update_prompt()
	queue_redraw()


func _process_riding(delta: float) -> void:
	_harpoon_hitbox.monitoring = false
	_flashlight_cone.monitoring = false
	_flashlight_cone.visible = false
	_sprite.texture = _textures[4] # Frame 4: cling

	var dy := Input.get_axis("move_up", "move_down")
	var dx := Input.get_axis("move_left", "move_right")
	_ride_offset.y = clampf(_ride_offset.y + dy * 175.0 * delta, -86.0, 38.0)
	_ride_offset.x = clampf(_ride_offset.x + dx * 135.0 * delta, -48.0, 48.0)
	global_position = _ride_target.global_position + _ride_offset
	if _ride_target.has_method("get_facing"):
		_facing = _ride_target.get_facing()
		_sprite.flip_h = (_facing < 0)
	_sprite.rotation = lerpf(_sprite.rotation, 0.16 * _facing, 0.2)


func start_riding(rare_fish: Node2D) -> void:
	_is_riding = true
	_ride_target = rare_fish
	_ride_offset = Vector2(0.0, -34.0)


func stop_riding(knockback_vel: Vector2 = Vector2.ZERO) -> void:
	_is_riding = false
	_ride_target = null
	velocity = knockback_vel
	_invuln_timer = 0.8


func apply_obstacle_hit(damage_o2: float) -> void:
	if _invuln_timer > 0.0:
		return
	_invuln_timer = 0.45
	o2 = maxf(0.0, o2 - damage_o2)
	_spawn_bubbles(6)
	if world_ref != null and world_ref.has_method("shake_camera"):
		world_ref.shake_camera(7.5, 0.22)


func register_catch(fish_id: String, display_name: String) -> void:
	session_catches[fish_id] = int(session_catches.get(fish_id, 0)) + 1
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_sfx("catch")
	if hud_ref != null:
		hud_ref.update_catches(session_catches)
		hud_ref.show_popup("+1 " + display_name)


func set_surface_zone(active: bool) -> void:
	_in_surface_zone = active


func set_nearby_stunned_rare(rare: Node2D) -> void:
	_nearby_stunned_rare = rare


func _update_prompt() -> void:
	if _prompt_lbl == null:
		return
	if not _is_riding and _nearby_stunned_rare != null and is_instance_valid(_nearby_stunned_rare):
		_prompt_lbl.text = "[E] 抓取/攀附"
		_prompt_lbl.visible = true
	elif not _is_riding and _in_surface_zone:
		_prompt_lbl.text = "[E] 浮出水面"
		_prompt_lbl.visible = true
	else:
		_prompt_lbl.visible = false


func _on_harpoon_area_hit(area: Area2D) -> void:
	var target := area.get_parent()
	if target == null:
		return
	if target.has_method("on_harpoon_hit"):
		target.on_harpoon_hit(self)


func _spawn_bubbles(count: int) -> void:
	for i in range(count):
		_bubbles.append({
			"pos": Vector2(randf_range(-16.0, 16.0), randf_range(-10.0, 10.0)),
			"radius": randf_range(2.2, 5.2),
			"speed": randf_range(42.0, 82.0),
			"life": randf_range(0.55, 1.1),
			"phase": randf_range(0.0, TAU)
		})


func _trigger_surface(emergency: bool) -> void:
	if _surfacing:
		return
	_surfacing = true
	var stm := get_node_or_null("/root/SceneTransitionManager")
	if stm != null:
		stm.transition_to_land(session_catches, emergency)


func _draw() -> void:
	for b in _bubbles:
		var a := clampf(b["life"], 0.0, 1.0)
		draw_circle(b["pos"], b["radius"], Color(0.75, 0.96, 1.0, 0.45 * a))
		draw_arc(b["pos"], b["radius"], 0.0, TAU, 10, Color(0.95, 1.0, 1.0, 0.8 * a), 1.2)

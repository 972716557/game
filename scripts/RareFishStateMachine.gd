extends Node2D
class_name RareFishStateMachine

## 4-stage Rare Abyssal Fish State Machine:
## 1. CAMOUFLAGED (cave shadow, harpoon immune, retreats if rushed)
## 2. STUNNED (after 2.2s flashlight cone exposure -> 4s mount window)
## 3. RIDING_DASH (high-speed dash spawning spike rocks & sea urchins; dodge to drain stamina)
## 4. EXHAUSTED -> CAPTURED (stamina == 0 -> auto capture)

const STM := preload("res://scripts/SceneTransitionManager.gd")

enum State { CAMOUFLAGED, STUNNED, RIDING_DASH, EXHAUSTED, CAPTURED }

const HOME_POS := Vector2(1075.0, 505.0)
const RETREAT_POS := Vector2(1175.0, 535.0)

var state: State = State.CAMOUFLAGED
var hud_ref: CanvasLayer
var world_ref: Node2D
var diver_ref: CharacterBody2D

var _sprite: Sprite2D
var _tex_camo: Texture2D
var _tex_stunned: Texture2D
var _tex_exhausted: Texture2D

var _facing: int = -1 # -1=left, 1=right (source faces left)
var _stun_charge: float = 0.0
var _stun_timer: float = 0.0
var _lit_areas: int = 0

var _grip: float = 100.0
var _stamina: float = 100.0
var _dash_dir: float = -1.0
var _dash_time: float = 0.0
var _obstacle_spawn_timer: float = 0.0
var _obstacles: Array[Node2D] = []
var _obstacle_textures: Array[Texture2D] = []

var _time: float = 0.0
var _deflect_flash: float = 0.0


func _ready() -> void:
	position = HOME_POS
	_tex_camo = STM.load_tex("res://assets/underwater/sliced/rare_0_camo.png")
	_tex_stunned = STM.load_tex("res://assets/underwater/sliced/rare_1_stunned.png")
	_tex_exhausted = STM.load_tex("res://assets/underwater/sliced/rare_2_exhausted.png")

	for p in [
		"res://assets/underwater/sliced/rock_spike_0.png",
		"res://assets/underwater/sliced/rock_spike_1.png",
		"res://assets/underwater/sliced/urchin_0.png",
		"res://assets/underwater/sliced/urchin_1.png"
	]:
		_obstacle_textures.append(STM.load_tex(p))

	_sprite = Sprite2D.new()
	_sprite.texture = _tex_camo
	_sprite.scale = Vector2(0.56, 0.56)
	add_child(_sprite)

	var hurt := Area2D.new()
	hurt.name = "RareHurtbox"
	hurt.collision_layer = 64
	hurt.collision_mask = 16
	var cs := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 38.0
	cap.height = 128.0
	cs.shape = cap
	cs.rotation = PI * 0.5
	hurt.add_child(cs)
	hurt.area_entered.connect(_on_area_entered)
	hurt.area_exited.connect(_on_area_exited)
	add_child(hurt)


func get_facing() -> int:
	return _facing


func _physics_process(delta: float) -> void:
	_time += delta
	if _deflect_flash > 0.0:
		_deflect_flash = maxf(0.0, _deflect_flash - delta)

	match state:
		State.CAMOUFLAGED:
			_process_camouflaged(delta)
		State.STUNNED:
			_process_stunned(delta)
		State.RIDING_DASH:
			_process_riding_dash(delta)
		State.EXHAUSTED:
			_process_exhausted(delta)
		State.CAPTURED:
			pass

	queue_redraw()


func _process_camouflaged(delta: float) -> void:
	_sprite.texture = _tex_camo
	# Subtle bioluminescent pulse in cave
	var pulse := 0.78 + 0.22 * sin(_time * 3.0)
	_sprite.modulate = Color(pulse, 0.92, 1.0, 0.92) if _deflect_flash <= 0.0 else Color(1.0, 0.65, 0.45)

	# Retreat deeper into cave if diver rushes close without stunning
	var target := HOME_POS + Vector2(0.0, sin(_time * 1.6) * 14.0)
	if diver_ref != null and global_position.distance_to(diver_ref.global_position) < 95.0 and diver_ref.velocity.length() > 165.0:
		target = RETREAT_POS
	position = position.lerp(target, 1.0 - exp(-3.5 * delta))
	_facing = -1
	_sprite.flip_h = false

	# Flashlight exposure accumulation (2.2s to stun)
	if _lit_areas > 0:
		_stun_charge += delta
		if _stun_charge >= 2.2:
			_enter_stunned()
	else:
		_stun_charge = maxf(0.0, _stun_charge - delta * 0.5)


func _enter_stunned() -> void:
	state = State.STUNNED
	_stun_charge = 0.0
	_stun_timer = 4.0
	_sprite.texture = _tex_stunned
	_sprite.modulate = Color.WHITE
	if world_ref != null and world_ref.has_method("spawn_bubble_burst"):
		world_ref.spawn_bubble_burst(global_position, 14)
	if hud_ref != null:
		hud_ref.show_popup("稀有鱼眩晕！游近按 [E] 攀附", Color(1.0, 0.92, 0.45))


func _process_stunned(delta: float) -> void:
	_stun_timer -= delta
	position.y += sin(_time * 6.0) * 12.0 * delta

	if diver_ref != null:
		if global_position.distance_to(diver_ref.global_position) < 135.0:
			diver_ref.set_nearby_stunned_rare(self)
		else:
			diver_ref.set_nearby_stunned_rare(null)

	if _stun_timer <= 0.0:
		if diver_ref != null:
			diver_ref.set_nearby_stunned_rare(null)
		state = State.CAMOUFLAGED


func try_mount(diver: CharacterBody2D) -> bool:
	if state != State.STUNNED:
		return false
	diver_ref = diver
	diver.set_nearby_stunned_rare(null)
	diver.start_riding(self)

	state = State.RIDING_DASH
	_grip = 100.0
	_stamina = 100.0
	_dash_dir = -1.0
	_dash_time = 0.0
	_obstacle_spawn_timer = 0.45
	_sprite.texture = _tex_camo
	_sprite.modulate = Color(1.0, 0.95, 0.88)

	if hud_ref != null:
		hud_ref.set_riding_bars(true, 1.0, 1.0)
		hud_ref.show_popup("紧抓不放！W/S 闪避礁石与海胆！", Color(1.0, 0.82, 0.38))
	return true


func _process_riding_dash(delta: float) -> void:
	_dash_time += delta
	# Surge back and forth across mid-water at high speed
	var speed := 320.0
	position.x += _dash_dir * speed * delta
	position.y = clampf(375.0 + sin(_dash_time * 2.4) * 115.0, 210.0, 540.0)

	if position.x <= 240.0:
		position.x = 240.0
		_dash_dir = 1.0
	elif position.x >= 1020.0:
		position.x = 1020.0
		_dash_dir = -1.0

	_facing = 1 if _dash_dir > 0.0 else -1
	_sprite.flip_h = (_facing > 0)

	# Spawn hazards ahead of the dash path
	_obstacle_spawn_timer -= delta
	if _obstacle_spawn_timer <= 0.0:
		_obstacle_spawn_timer = randf_range(0.55, 0.85)
		_spawn_obstacle()

	# Check obstacle collisions against diver
	for i in range(_obstacles.size() - 1, -1, -1):
		var ob: Node2D = _obstacles[i]
		if not is_instance_valid(ob):
			_obstacles.remove_at(i)
			continue
		if diver_ref != null and ob.global_position.distance_to(diver_ref.global_position) < 42.0:
			_grip = maxf(0.0, _grip - 25.0)
			diver_ref.apply_obstacle_hit(7.0)
			ob.queue_free()
			_obstacles.remove_at(i)
			if _grip <= 0.0:
				_throw_off_diver()
				return

	# Drain fish stamina while player holds on
	_stamina = maxf(0.0, _stamina - 13.5 * delta)
	if hud_ref != null:
		hud_ref.set_riding_bars(true, _grip / 100.0, _stamina / 100.0)

	if _stamina <= 0.0:
		_enter_exhausted()


func _spawn_obstacle() -> void:
	if _obstacle_textures.is_empty() or get_parent() == null:
		return
	var ob := Node2D.new()
	var idx := randi() % _obstacle_textures.size()
	var sp := Sprite2D.new()
	sp.texture = _obstacle_textures[idx]
	var is_urchin := idx >= 2
	sp.scale = Vector2(0.32, 0.32) if is_urchin else Vector2(0.38, 0.38)
	ob.add_child(sp)

	var spawn_x := clampf(position.x + _dash_dir * 460.0, 120.0, 1180.0)
	var spawn_y := randf_range(210.0, 560.0)
	ob.position = Vector2(spawn_x, spawn_y)
	get_parent().add_child(ob)
	_obstacles.append(ob)

	# Auto-cleanup after 3.2s
	var tw := ob.create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(ob, "modulate:a", 0.0, 0.4)
	tw.tween_callback(ob.queue_free)


func _throw_off_diver() -> void:
	_clear_obstacles()
	if hud_ref != null:
		hud_ref.set_riding_bars(false)
		hud_ref.show_popup("握力耗尽被甩开！稀有鱼逃回洞穴", Color(1.0, 0.48, 0.42))
	if diver_ref != null:
		diver_ref.stop_riding(Vector2(-_dash_dir * 160.0, -90.0))
	state = State.CAMOUFLAGED


func _enter_exhausted() -> void:
	state = State.EXHAUSTED
	_clear_obstacles()
	_sprite.texture = _tex_exhausted
	if hud_ref != null:
		hud_ref.set_riding_bars(false)
	if diver_ref != null:
		diver_ref.stop_riding(Vector2(0.0, -50.0))
		diver_ref.register_catch("rare_abyss_perch", "深海幻光鲈 ★稀有")
	if world_ref != null and world_ref.has_method("spawn_bubble_burst"):
		world_ref.spawn_bubble_burst(global_position, 22)

	var tw := create_tween()
	tw.tween_interval(1.1)
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func() -> void:
		state = State.CAPTURED
		queue_free()
	)


func _process_exhausted(_delta: float) -> void:
	position.y += 12.0 * _delta


func _clear_obstacles() -> void:
	for ob in _obstacles:
		if is_instance_valid(ob):
			ob.queue_free()
	_obstacles.clear()


func on_harpoon_hit(diver: CharacterBody2D) -> void:
	if state == State.CAMOUFLAGED:
		_deflect_flash = 0.25
		if world_ref != null and world_ref.has_method("shake_camera"):
			world_ref.shake_camera(3.0, 0.1)
		if hud_ref != null:
			hud_ref.show_popup("拟态护甲弹开！请用右键/[F]手电照射致晕", Color(0.75, 0.92, 1.0))
		diver.velocity = (diver.global_position - global_position).normalized() * 140.0


func _on_area_entered(area: Area2D) -> void:
	if area.name == "FlashlightCone":
		_lit_areas += 1


func _on_area_exited(area: Area2D) -> void:
	if area.name == "FlashlightCone":
		_lit_areas = maxi(0, _lit_areas - 1)


func _draw() -> void:
	if state == State.CAMOUFLAGED and _stun_charge > 0.05:
		var prog := clampf(_stun_charge / 2.2, 0.0, 1.0)
		draw_arc(Vector2(0, -64), 18.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 20, Color(1.0, 0.92, 0.42, 0.9), 3.5)
	elif state == State.STUNNED:
		for i in range(3):
			var ang := _time * 4.5 + i * TAU / 3.0
			var sp := Vector2(cos(ang) * 34.0, -56.0 + sin(ang) * 10.0)
			draw_circle(sp, 5.0, Color(1.0, 0.92, 0.32, 0.95))
	elif state == State.CAMOUFLAGED:
		# Periodic cave bubble hint
		var b_y := -fmod(_time * 36.0, 72.0) - 20.0
		draw_circle(Vector2(-12.0 + sin(_time * 3.0) * 6.0, b_y), 3.5, Color(0.65, 0.95, 1.0, 0.55))

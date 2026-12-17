extends Node2D
class_name UnderwaterWorld

## Builds the Side-Scrolling Underwater Fishing Scene:
## - underwater_bg.jpg (1280x720) + ambient rising bubbles
## - Seafloor & cave boundary collisions
## - SurfaceExitZone at top-left wooden pier sunlit water
## - NormalFishAI schools + RareFishStateMachine in right reef cave
## - DiverController + UnderwaterHUD + Camera2D micro-shake

var _hud: CanvasLayer
var _diver: CharacterBody2D
var _cam: Camera2D
var _shake_timer: float = 0.0
var _shake_intensity: float = 0.0
var _burst_bubbles: Array[Dictionary] = []


const STM := preload("res://scripts/SceneTransitionManager.gd")
const UnderwaterHUDScript := preload("res://scripts/UnderwaterHUD.gd")
const DiverScript := preload("res://scripts/DiverController.gd")
const NormalFishScript := preload("res://scripts/NormalFishAI.gd")
const RareFishScript := preload("res://scripts/RareFishStateMachine.gd")

func _ready() -> void:
	_build_background()
	_build_boundaries()
	_build_surface_exit()

	_hud = UnderwaterHUDScript.new()
	_hud.name = "UnderwaterHUD"
	add_child(_hud)

	_diver = DiverScript.new()
	_diver.name = "Diver"
	_diver.position = Vector2(185.0, 145.0)
	_diver.collision_layer = 2
	_diver.collision_mask = 1
	_diver.hud_ref = _hud
	_diver.world_ref = self

	_cam = Camera2D.new()
	_cam.position = Vector2(640.0, 360.0)
	_cam.limit_left = 0
	_cam.limit_top = 0
	_cam.limit_right = 1280
	_cam.limit_bottom = 720
	add_child(_cam)
	add_child(_diver)

	_spawn_normal_fish()
	_spawn_rare_fish()


func _process(delta: float) -> void:
	if _shake_timer > 0.0 and _cam != null:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		_cam.offset = Vector2(randf_range(-_shake_intensity, _shake_intensity), randf_range(-_shake_intensity, _shake_intensity))
		if _shake_timer <= 0.0:
			_cam.offset = Vector2.ZERO

	if not _burst_bubbles.is_empty():
		for i in range(_burst_bubbles.size() - 1, -1, -1):
			_burst_bubbles[i]["life"] -= delta
			_burst_bubbles[i]["pos"] += _burst_bubbles[i]["vel"] * delta
			_burst_bubbles[i]["vel"].y -= 60.0 * delta
			if _burst_bubbles[i]["life"] <= 0.0:
				_burst_bubbles.remove_at(i)
		queue_redraw()


func shake_camera(intensity: float, duration: float) -> void:
	_shake_intensity = intensity
	_shake_timer = duration


func spawn_bubble_burst(pos: Vector2, count: int) -> void:
	for i in range(count):
		_burst_bubbles.append({
			"pos": pos + Vector2(randf_range(-16, 16), randf_range(-16, 16)),
			"vel": Vector2(randf_range(-70, 70), randf_range(-90, -20)),
			"radius": randf_range(3.0, 7.0),
			"life": randf_range(0.5, 1.0)
		})


func _build_background() -> void:
	var bg_tex: Texture2D = STM.load_tex("res://assets/underwater/underwater_bg.jpg")
	if bg_tex == null:
		return
	var bg := Sprite2D.new()
	bg.name = "UnderwaterBG"
	bg.texture = bg_tex
	bg.centered = false
	bg.scale = Vector2(1.25, 1.25)
	bg.z_index = -10
	add_child(bg)


func _build_boundaries() -> void:
	var bounds := StaticBody2D.new()
	bounds.name = "SeafloorBounds"
	bounds.collision_layer = 1
	bounds.collision_mask = 0
	add_child(bounds)

	# Seafloor & lower rock beds
	var floor_poly := CollisionPolygon2D.new()
	floor_poly.polygon = PackedVector2Array([
		Vector2(0, 620), Vector2(360, 625), Vector2(640, 665),
		Vector2(980, 645), Vector2(1280, 600), Vector2(1280, 740), Vector2(0, 740)
	])
	bounds.add_child(floor_poly)


func _build_surface_exit() -> void:
	var exit_zone := Area2D.new()
	exit_zone.name = "SurfaceExitZone"
	exit_zone.collision_layer = 8
	exit_zone.collision_mask = 2
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(440.0, 110.0)
	cs.shape = rect
	cs.position = Vector2(240.0, 95.0)
	exit_zone.add_child(cs)
	add_child(exit_zone)

	exit_zone.body_entered.connect(func(body: Node2D) -> void:
		if body.has_method("set_surface_zone"):
			body.set_surface_zone(true)
	)
	exit_zone.body_exited.connect(func(body: Node2D) -> void:
		if body.has_method("set_surface_zone"):
			body.set_surface_zone(false)
	)


func _spawn_normal_fish() -> void:
	var configs := [
		["mackerel", Vector2(420, 270), 260.0, 760.0, 1.0],
		["seabass", Vector2(680, 360), 340.0, 880.0, -1.0],
		["sardine", Vector2(520, 230), 240.0, 820.0, 1.0],
		["sardine", Vector2(565, 252), 240.0, 820.0, 1.0],
		["mackerel", Vector2(760, 460), 380.0, 920.0, -1.0],
		["seabass", Vector2(380, 500), 240.0, 740.0, 1.0],
		["sardine", Vector2(620, 410), 300.0, 860.0, -1.0],
		["mackerel", Vector2(490, 560), 280.0, 820.0, 1.0]
	]
	for c in configs:
		var f = NormalFishScript.new()
		f.setup(c[0], c[1], c[2], c[3], c[4])
		add_child(f)


func _spawn_rare_fish() -> void:
	var rare = RareFishScript.new()
	rare.name = "RareAbyssalFish"
	rare.hud_ref = _hud
	rare.world_ref = self
	rare.diver_ref = _diver
	add_child(rare)


func _draw() -> void:
	for b in _burst_bubbles:
		var a := clampf(b["life"], 0.0, 1.0)
		draw_circle(b["pos"], b["radius"], Color(0.76, 0.96, 1.0, 0.45 * a))
		draw_arc(b["pos"], b["radius"], 0.0, TAU, 10, Color(0.95, 1.0, 1.0, 0.85 * a), 1.4)

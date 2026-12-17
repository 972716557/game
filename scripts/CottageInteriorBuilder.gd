extends Node2D
class_name CottageInteriorBuilder

## 1:1 Native HD Cottage Interior (1280x720):
## - Static 1:1 background res://assets/scenes/scene_cottage_interior.jpg
## - Colliders around bed, fireplace, bookshelf, kitchen counters, dining table & chest
## - Cozy flickering hearth glow + rising kettle steam
## - Interactive Bed ([E] 休息到明天), Storage Chest ([E] 查看鱼获箱), and Front Door Exit -> HomeCottage

const W := 1280.0
const H := 720.0
const STM := preload("res://scripts/SceneTransitionManager.gd")
const SM := preload("res://scripts/SceneManager.gd")

var _player: Player2D
var _shiba: ShibaFollower2D
var _time: float = 0.0
var _fx_node: Node2D
var _is_sleeping_seq: bool = false


func _ready() -> void:
	var bg_tex := STM.load_tex("res://assets/scenes/scene_cottage_interior.jpg")
	if bg_tex != null:
		var bg := Sprite2D.new()
		bg.name = "CottageInteriorBG"
		bg.texture = bg_tex
		bg.centered = false
		bg.scale = Vector2(W / float(bg_tex.get_width()), H / float(bg_tex.get_height()))
		bg.z_index = -10
		add_child(bg)

	_fx_node = Node2D.new()
	_fx_node.z_index = -2
	_fx_node.draw.connect(_draw_hearth_fx)
	add_child(_fx_node)

	_build_collisions()
	_build_player_and_shiba()
	_build_triggers()

	var hud := get_node_or_null("MinimalHUD")
	if hud != null and hud.has_method("show_zone_banner"):
		hud.show_zone_banner("外祖父的海鲜老馆")


func _process(delta: float) -> void:
	_time += delta
	if _fx_node != null:
		_fx_node.queue_redraw()


func _n(nx: float, ny: float) -> Vector2:
	return Vector2(nx * W, ny * H)


func _build_collisions() -> void:
	var walls := StaticBody2D.new()
	walls.name = "InteriorCollisions"
	walls.collision_layer = 1
	walls.collision_mask = 0
	add_child(walls)

	# Bed & nightstand (top-left)
	_add_poly(walls, "Col_Bed", [_n(0.0, 0.0), _n(0.35, 0.0), _n(0.35, 0.50), _n(0.28, 0.52), _n(0.26, 0.59), _n(0.13, 0.62), _n(0.0, 0.62)])
	# Fireplace, bookshelf & kitchen back wall
	_add_poly(walls, "Col_BackWall", [_n(0.35, 0.0), _n(0.86, 0.0), _n(0.86, 0.46), _n(0.58, 0.46), _n(0.58, 0.44), _n(0.35, 0.44)])
	# Left chest & rod wall
	_add_poly(walls, "Col_LeftChest", [_n(0.0, 0.62), _n(0.16, 0.62), _n(0.16, 0.78), _n(0.05, 0.94), _n(0.0, 0.94)])
	# Right kitchen counter & dining table + chairs
	_add_poly(walls, "Col_RightKitchenTable", [_n(0.86, 0.46), _n(1.0, 0.46), _n(1.0, 0.94), _n(0.88, 0.94), _n(0.76, 0.80), _n(0.76, 0.60), _n(0.86, 0.54)])
	# Bottom wall (leaving center welcome mat x=0.43..0.57 open)
	_add_poly(walls, "Col_BotL", [_n(0.0, 0.94), _n(0.43, 0.94), _n(0.43, 1.0), _n(0.0, 1.0)])
	_add_poly(walls, "Col_BotR", [_n(0.57, 0.94), _n(1.0, 0.94), _n(1.0, 1.0), _n(0.57, 1.0)])


func _add_poly(body: StaticBody2D, poly_name: String, pts: Array) -> void:
	var cp := CollisionPolygon2D.new()
	cp.name = poly_name
	cp.polygon = PackedVector2Array(pts)
	body.add_child(cp)


func _build_player_and_shiba() -> void:
	var ysort := Node2D.new()
	ysort.name = "WorldEntities"
	ysort.y_sort_enabled = true
	add_child(ysort)

	var spawn_pos := _n(0.50, 0.80)

	_player = Player2D.new()
	_player.name = "Protagonist"
	_player.position = spawn_pos
	_player.collision_layer = 2
	_player.collision_mask = 1
	_player.world_bounds = Rect2(32.0, 40.0, W - 64.0, H - 60.0)
	_player.hud_ref = get_node_or_null("MinimalHUD") as MinimalHarborHUD
	ysort.add_child(_player)

	var shiba := ShibaFollower2D.new()
	shiba.name = "ShibaCompanion"
	shiba.position = _n(0.43, 0.82)
	shiba.collision_layer = 4
	shiba.collision_mask = 1
	shiba.world_bounds = Rect2(32.0, 40.0, W - 64.0, H - 60.0)
	ysort.add_child(shiba)
	shiba.set_target(_player)
	_player.shiba_ref = shiba
	_shiba = shiba


func _build_triggers() -> void:
	# 1. Front Door Welcome Mat -> HomeCottage
	var exit_out := Area2D.new()
	exit_out.name = "ExitToOutside"
	exit_out.position = _n(0.50, 0.92)
	exit_out.collision_layer = 8
	exit_out.collision_mask = 2
	var ecs := CollisionShape2D.new()
	var erect := RectangleShape2D.new()
	erect.size = Vector2(120, 44)
	ecs.shape = erect
	exit_out.add_child(ecs)
	exit_out.add_child(SM.make_exit_badge("◂ 离开渔屋", Vector2(-46, -42)))
	exit_out.body_entered.connect(func(b: Node2D) -> void:
		if b == _player:
			var sm := get_node_or_null("/root/SceneManager")
			if sm != null and sm.can_trigger_exit():
				sm.go_to("Zone1_OldMainStreet", "from_interior")
	)
	add_child(exit_out)

	# 2. Bed Hotspot ([E] 休息到明天) -> plays 4-frame sleep anims for Player & Shiba
	_add_hotspot("BedSleepZone", _n(0.24, 0.58), 52.0, "[E] 休息到明天", func() -> void:
		_run_sleep_sequence()
	)

	# 3. Storage Chest Hotspot ([E] 查看鱼获箱)
	_add_hotspot("ChestZone", _n(0.14, 0.78), 52.0, "[E] 查看鱼获箱", func() -> void:
		var stm := get_node_or_null("/root/SceneTransitionManager")
		var hud := get_node_or_null("MinimalHUD")
		if stm != null and hud != null and hud.has_method("show_zone_banner"):
			var inv: Dictionary = stm.inventory
			var fish_total := int(inv.get("mackerel", 0)) + int(inv.get("seabass", 0)) + int(inv.get("sardine", 0)) + int(inv.get("rare_abyss_perch", 0))
			var shell_total := int(inv.get("shell", 0)) + int(inv.get("starfish", 0))
			hud.show_zone_banner("鱼获箱：海鱼 %d 条 · 贝壳海星 %d 个" % [fish_total, shell_total])
	)


func _add_hotspot(node_name: String, pos: Vector2, rad: float, prompt: String, cb: Callable) -> void:
	var a := Area2D.new()
	a.name = node_name
	a.position = pos
	a.collision_layer = 8
	a.collision_mask = 2
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = rad
	cs.shape = c
	a.add_child(cs)
	a.body_entered.connect(func(b: Node2D) -> void:
		if b == _player:
			_player.set_portal_prompt(prompt, cb)
	)
	a.body_exited.connect(func(b: Node2D) -> void:
		if b == _player and _player.active_portal_name == prompt:
			_player.set_portal_prompt("")
	)
	add_child(a)


func _run_sleep_sequence() -> void:
	if _is_sleeping_seq or _player == null:
		return
	_is_sleeping_seq = true
	_player.start_sleep(_n(0.215, 0.455))
	if _shiba != null:
		_shiba.start_sleep(_n(0.90, 0.87))

	var hud := get_node_or_null("MinimalHUD")
	if hud != null and hud.has_method("show_zone_banner"):
		hud.show_zone_banner("晚安，好梦…")

	await get_tree().create_timer(1.5).timeout

	var curtain := ColorRect.new()
	curtain.anchors_preset = Control.PRESET_FULL_RECT
	curtain.anchor_right = 1.0
	curtain.anchor_bottom = 1.0
	curtain.color = Color(0.03, 0.04, 0.08, 0.0)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	layer.layer = 80
	layer.add_child(curtain)
	add_child(layer)

	var tw := create_tween()
	tw.tween_property(curtain, "color:a", 1.0, 0.45)
	await tw.finished

	var stm := get_node_or_null("/root/SceneTransitionManager")
	if stm != null:
		stm.day += 1
		if hud != null and hud.has_method("refresh_day"):
			hud.refresh_day(stm.day)

	_player.stop_sleep(_n(0.26, 0.62))
	if _shiba != null:
		_shiba.stop_sleep(_n(0.32, 0.64))

	var tw2 := create_tween()
	tw2.tween_property(curtain, "color:a", 0.0, 0.45)
	await tw2.finished
	layer.queue_free()

	if stm != null and hud != null and hud.has_method("show_zone_banner"):
		hud.show_zone_banner("早安！第 %d 天 · 春" % stm.day)
	_is_sleeping_seq = false


func _draw_hearth_fx() -> void:
	# Flickering fireplace glow
	var hearth := _n(0.415, 0.36)
	var pulse := 0.14 + 0.05 * sin(_time * 7.5) + 0.03 * cos(_time * 13.0)
	_fx_node.draw_circle(hearth, 95.0, Color(1.0, 0.62, 0.22, pulse * 0.55))
	_fx_node.draw_circle(hearth, 46.0, Color(1.0, 0.80, 0.38, pulse))

	# Subtle kettle steam wisps
	var kettle := _n(0.768, 0.24)
	for i in range(3):
		var ph := fmod(_time * 0.45 + float(i) * 0.33, 1.0)
		var p := kettle + Vector2(sin(ph * 5.0 + float(i)) * 4.0, -ph * 26.0)
		_fx_node.draw_circle(p, 3.0 + ph * 4.5, Color(0.98, 0.98, 0.96, sin(ph * PI) * 0.28))

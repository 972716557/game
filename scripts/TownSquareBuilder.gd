extends Node2D
class_name TownSquareBuilder

## 1:1 Native HD Town Square (1280x720):
## - Static 1:1 background res://assets/scenes/scene_town_square.jpg
## - Colliders around Town Hall, Clinic, Greenhouse, Fountain, Market Stalls & Cliffs
## - Exits: Left -> HomeCottage, Right -> HarborPier, Top Stairs -> Construction Notice

const W := 1280.0
const H := 720.0
const STM := preload("res://scripts/SceneTransitionManager.gd")
const NPCScene := preload("res://scenes/prefabs/TownNPC.tscn")

var _player: Player2D


func _ready() -> void:
	var bg_tex := STM.load_tex("res://assets/scenes/scene_town_square.jpg")
	if bg_tex != null:
		var bg := Sprite2D.new()
		bg.name = "TownSquareBG"
		bg.texture = bg_tex
		bg.centered = false
		bg.scale = Vector2(W / float(bg_tex.get_width()), H / float(bg_tex.get_height()))
		bg.z_index = -10
		add_child(bg)

	_build_collisions()
	_build_player_and_shiba()
	_build_triggers()

	var hud := get_node_or_null("MinimalHUD")
	if hud != null and hud.has_method("show_zone_banner"):
		hud.show_zone_banner("小镇中心广场")


func _n(nx: float, ny: float) -> Vector2:
	return Vector2(nx * W, ny * H)


func _build_collisions() -> void:
	var walls := StaticBody2D.new()
	walls.name = "SquareCollisions"
	walls.collision_layer = 1
	walls.collision_mask = 0
	add_child(walls)

	_add_poly(walls, "Col_TownHall", [_n(0.11, 0.14), _n(0.37, 0.14), _n(0.37, 0.36), _n(0.11, 0.32)])
	_add_poly(walls, "Col_Clinic", [_n(0.38, 0.12), _n(0.55, 0.12), _n(0.55, 0.30), _n(0.38, 0.30)])
	_add_poly(walls, "Col_Greenhouse", [_n(0.68, 0.18), _n(0.92, 0.24), _n(0.92, 0.44), _n(0.68, 0.38)])
	_add_poly(walls, "Col_Fountain", [
		_n(0.45, 0.47), _n(0.55, 0.47), _n(0.58, 0.54), _n(0.55, 0.61),
		_n(0.45, 0.61), _n(0.42, 0.54)
	])
	_add_poly(walls, "Col_VegStall", [_n(0.15, 0.62), _n(0.30, 0.62), _n(0.30, 0.81), _n(0.15, 0.81)])
	_add_poly(walls, "Col_SeafoodStall", [_n(0.70, 0.62), _n(0.85, 0.62), _n(0.85, 0.81), _n(0.70, 0.81)])

	# Upper cliff & fences (leaving top stone stairs x=0.58..0.72 open)
	_add_poly(walls, "Col_UpperCliffL", [_n(0.0, 0.0), _n(0.58, 0.0), _n(0.58, 0.16), _n(0.0, 0.18)])
	_add_poly(walls, "Col_UpperCliffR", [_n(0.73, 0.0), _n(1.0, 0.0), _n(1.0, 0.26), _n(0.73, 0.20)])

	# Lower hedges & trees (leaving bottom center path & left/right exits open)
	_add_poly(walls, "Col_BotL", [_n(0.0, 0.82), _n(0.42, 0.86), _n(0.42, 1.0), _n(0.0, 1.0)])
	_add_poly(walls, "Col_BotR", [_n(0.58, 0.86), _n(1.0, 0.82), _n(1.0, 1.0), _n(0.58, 1.0)])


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

	var sm := get_node_or_null("/root/SceneManager")
	var skey: String = str(sm.pending_spawn_key) if sm != null else "from_home"
	var spawn_pos := _n(0.91, 0.62) if skey == "from_harbor" else _n(0.09, 0.62)

	_player = Player2D.new()
	_player.name = "Protagonist"
	_player.position = spawn_pos
	_player.collision_layer = 2
	_player.collision_mask = 1
	_player.world_bounds = Rect2(24.0, 32.0, W - 48.0, H - 64.0)
	_player.hud_ref = get_node_or_null("MinimalHUD") as MinimalHarborHUD
	ysort.add_child(_player)

	var shiba := ShibaFollower2D.new()
	shiba.name = "ShibaCompanion"
	shiba.position = spawn_pos + Vector2(28.0 if skey == "from_harbor" else -28.0, 18.0)
	shiba.collision_layer = 4
	shiba.collision_mask = 1
	shiba.world_bounds = Rect2(24.0, 32.0, W - 48.0, H - 64.0)
	ysort.add_child(shiba)
	shiba.set_target(_player)
	_player.shiba_ref = shiba

	if sm != null:
		sm.pending_spawn_key = "default"

	# Place Town Square NPCs in Y-Sorted WorldEntities
	var prog := NPCScene.instantiate()
	prog.position = _n(0.36, 0.50)
	prog.setup("programmer", "程序员 · 阿码", "res://assets/npcs/sliced/npc_programmer.png", [
		"这海风比公司工位的空调舒服多了……只要 Wi-Fi 别断，我能在这写一辈子代码。",
		"对了，你抓到的稀奇海鱼要不要录入图鉴？等我写完这个 Bug 就帮你做个电子图鉴！"
	])
	ysort.add_child(prog)

	var florist := NPCScene.instantiate()
	florist.position = _n(0.74, 0.44)
	florist.setup("florist", "花店老板 · 小禾", "res://assets/npcs/sliced/npc_florist.png", [
		"海港阳光这么好，最适合种些向日葵和南瓜了。",
		"家里菜地要是缺种子，随时来我这儿挑，今天刚到了几包新花种呢。"
	])
	ysort.add_child(florist)


func _build_triggers() -> void:
	# Left Exit -> HomeCottage
	_add_exit("ExitToHome", _n(0.025, 0.62), Vector2(72, 160), "◂ 渔屋家园", Vector2(20, -44), func() -> void:
		var sm := get_node_or_null("/root/SceneManager")
		if sm != null and sm.can_trigger_exit():
			sm.go_to("HomeCottage", "from_town")
	)
	# Right Exit -> HarborPier
	_add_exit("ExitToHarbor", _n(0.975, 0.62), Vector2(72, 160), "渔港码头 ▸", Vector2(-115, -44), func() -> void:
		var sm := get_node_or_null("/root/SceneManager")
		if sm != null and sm.can_trigger_exit():
			sm.go_to("HarborPier", "from_town")
	)
	# Top Stairs -> Construction Notice
	_add_exit("ExitNorthStairs", _n(0.68, 0.08), Vector2(110, 48), "▲ 后山温泉", Vector2(-48, -16), func() -> void:
		var hud := get_node_or_null("MinimalHUD")
		if hud != null and hud.has_method("show_zone_banner"):
			hud.show_zone_banner("后山温泉与灯塔（建设中）")
	)


func _add_exit(exit_name: String, pos: Vector2, sz: Vector2, badge_text: String, badge_off: Vector2, cb: Callable) -> void:
	var a := Area2D.new()
	a.name = exit_name
	a.position = pos
	a.collision_layer = 8
	a.collision_mask = 2
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = sz
	cs.shape = rect
	a.add_child(cs)
	a.draw.connect(func() -> void:
		a.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.52))
		a.draw_circle(Vector2.ZERO, 18.0, Color(1.0, 0.90, 0.48, 0.28))
		a.draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 18, Color(1.0, 0.96, 0.72, 0.65), 2.0)
		a.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	)
	var sm_script := preload("res://scripts/SceneManager.gd")
	a.add_child(sm_script.make_exit_badge(badge_text, badge_off))
	a.body_entered.connect(func(b: Node2D) -> void:
		if b == _player:
			cb.call()
	)
	add_child(a)

extends Node2D
class_name HarborPierBuilder

## 1:1 Native HD Harbor Pier (1280x720):
## - Static 1:1 background res://assets/scenes/scene_harbor_pier.jpg
## - Colliders around Warehouse, Crane, Seawall, Deep Sea & Moored Boat (wooden pier stays walkable)
## - Left Exit -> TownSquare, Pier End (0.85, 0.72) -> [E] 跳入海中 (UnderwaterScene)

const W := 1280.0
const H := 720.0
const STM := preload("res://scripts/SceneTransitionManager.gd")
const NPCScene := preload("res://scenes/prefabs/TownNPC.tscn")

var _player: Player2D


func _ready() -> void:
	var bg_tex := STM.load_tex("res://assets/scenes/scene_harbor_pier.jpg")
	if bg_tex != null:
		var bg := Sprite2D.new()
		bg.name = "HarborPierBG"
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
		hud.show_zone_banner("渔港码头")


func _n(nx: float, ny: float) -> Vector2:
	return Vector2(nx * W, ny * H)


func _build_collisions() -> void:
	var walls := StaticBody2D.new()
	walls.name = "HarborCollisions"
	walls.collision_layer = 1
	walls.collision_mask = 0
	add_child(walls)

	_add_poly(walls, "Col_Warehouse", [_n(0.09, 0.14), _n(0.41, 0.14), _n(0.41, 0.44), _n(0.09, 0.44)])
	_add_poly(walls, "Col_Crane", [_n(0.48, 0.14), _n(0.64, 0.14), _n(0.64, 0.34), _n(0.48, 0.34)])
	_add_poly(walls, "Col_UpperCliff", [_n(0.0, 0.0), _n(1.0, 0.0), _n(1.0, 0.36), _n(0.64, 0.36), _n(0.44, 0.12), _n(0.0, 0.12)])

	# Seawall left of wooden pier stairs
	_add_poly(walls, "Col_SeawallL", [_n(0.0, 0.74), _n(0.46, 0.46), _n(0.49, 0.52), _n(0.0, 0.84)])

	# Deep sea & boat cove (keeps L-shaped wooden pier walkable out to 0.88, 0.74)
	_add_poly(walls, "Col_SouthSea", [_n(0.0, 0.84), _n(0.28, 0.72), _n(0.52, 0.68), _n(0.74, 0.82), _n(0.92, 0.76), _n(1.0, 0.74), _n(1.0, 1.0), _n(0.0, 1.0)])
	_add_poly(walls, "Col_EastSea", [_n(0.64, 0.36), _n(1.0, 0.36), _n(1.0, 0.74), _n(0.91, 0.70), _n(0.88, 0.60), _n(0.65, 0.44)])
	_add_poly(walls, "Col_BoatCove", [_n(0.44, 0.58), _n(0.62, 0.54), _n(0.74, 0.74), _n(0.50, 0.76)])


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
	var stm := get_node_or_null("/root/SceneTransitionManager")
	var skey: String = str(sm.pending_spawn_key) if sm != null else "from_town"
	var from_uw: bool = skey == "from_underwater" or (stm != null and bool(stm.spawn_at_pier_end))
	var spawn_pos := _n(0.83, 0.70) if from_uw else _n(0.09, 0.45)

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
	shiba.position = spawn_pos + Vector2(-28.0, 18.0)
	shiba.collision_layer = 4
	shiba.collision_mask = 1
	shiba.world_bounds = Rect2(24.0, 32.0, W - 48.0, H - 64.0)
	ysort.add_child(shiba)
	shiba.set_target(_player)
	_player.shiba_ref = shiba

	if sm != null:
		sm.pending_spawn_key = "default"
	if stm != null:
		stm.spawn_at_pier_end = false

	# Place Harbor Pier NPC in Y-Sorted WorldEntities
	var fishmonger := NPCScene.instantiate()
	fishmonger.position = _n(0.38, 0.47)
	fishmonger.setup("fishmonger", "卖鱼大叔 · 老海", "res://assets/npcs/sliced/npc_fishmonger.png", [
		"哈哈，小伙子今天下海收获怎么样？新鲜海货我这儿全收！",
		"往右边木栈道走到头就能跳海，水底下好东西多着呢，注意看着点氧气！"
	])
	ysort.add_child(fishmonger)


func _build_triggers() -> void:
	# Left Exit -> TownSquare
	var exit_sq := Area2D.new()
	exit_sq.name = "ExitToTownSquare"
	exit_sq.position = _n(0.025, 0.45)
	exit_sq.collision_layer = 8
	exit_sq.collision_mask = 2
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(72, 160)
	cs.shape = rect
	exit_sq.add_child(cs)
	exit_sq.draw.connect(func() -> void:
		exit_sq.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.52))
		exit_sq.draw_circle(Vector2.ZERO, 18.0, Color(1.0, 0.90, 0.48, 0.28))
		exit_sq.draw_arc(Vector2.ZERO, 15.0, 0.0, TAU, 18, Color(1.0, 0.96, 0.72, 0.65), 2.0)
		exit_sq.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	)
	var sm_script := preload("res://scripts/SceneManager.gd")
	exit_sq.add_child(sm_script.make_exit_badge("◂ 小镇广场", Vector2(20, -44)))
	exit_sq.body_entered.connect(func(b: Node2D) -> void:
		if b == _player:
			var sm := get_node_or_null("/root/SceneManager")
			if sm != null and sm.can_trigger_exit():
				sm.go_to("TownSquare", "from_harbor")
	)
	add_child(exit_sq)

	# Pier-end Dive Trigger (0.85, 0.72) -> UnderwaterScene
	var dive := Area2D.new()
	dive.name = "PierDiveTrigger"
	dive.position = _n(0.85, 0.72)
	dive.collision_layer = 8
	dive.collision_mask = 2
	var dcs := CollisionShape2D.new()
	var dc := CircleShape2D.new()
	dc.radius = 52.0
	dcs.shape = dc
	dive.add_child(dcs)
	dive.body_entered.connect(func(b: Node2D) -> void:
		if b.has_method("set_dive_prompt"):
			b.set_dive_prompt(true)
	)
	dive.body_exited.connect(func(b: Node2D) -> void:
		if b.has_method("set_dive_prompt"):
			b.set_dive_prompt(false)
	)
	add_child(dive)

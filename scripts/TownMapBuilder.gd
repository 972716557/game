extends Node2D
class_name TownMapBuilder

## Hand-Painted Panoramic Base Map (town_base_map.jpg 1024x576 @ 4.0x = 4096x2304):
## - GroundLayer: Single static Sprite2D (town_base_map.jpg)
## - TerrainLayer: StaticBody2D colliders along coastline, river/waterfall, and terrace cliffs
##   (keeps all stone staircases and the stone arch bridge open & walkable!)
## - YSortObjects (y_sort_enabled): Player, Shiba, Buildings, Facilities, Trees, Bushes
##   with adaptive Contact Shadows + 0.65 roof/canopy occlusion fade
## - Triggers: 5 Zone Banners, Indoor Portals, Hot Spring, Beach Pickups, Pier Dive Trigger

const MAP_W := 4096.0
const MAP_H := 2304.0
const MAP_SCALE := 4.0

const PrefabScene := preload("res://scenes/prefabs/TownObjectPrefab.tscn")
const STM := preload("res://scripts/SceneTransitionManager.gd")

@onready var _ground: Node2D = $GroundLayer
@onready var _terrain: Node2D = $TerrainLayer
@onready var _ysort: Node2D = $YSortObjects
@onready var _triggers: Node2D = $Triggers
@onready var _hud: MinimalHarborHUD = $MinimalHUD

var _player: Player2D
var _current_zone: String = ""


func _ready() -> void:
	var atmos := CanvasModulate.new()
	atmos.name = "WarmSunlightTint"
	atmos.color = Color(1.0, 0.97, 0.93, 1.0)
	add_child(atmos)

	_build_base_map()
	_build_world_collisions()
	_populate_objects()
	_build_triggers()
	_spawn_player_and_shiba()


func _n(nx: float, ny: float) -> Vector2:
	return Vector2(nx * MAP_W, ny * MAP_H)


func _build_base_map() -> void:
	# Load 3x2 lossless HD chunks (4096x2304 total) with Clamp + Linear (no mipmap blur)
	var cols := 3
	var rows := 2
	var cw := int(MAP_W) / cols # 1365
	var ch := int(MAP_H) / rows # 1152
	var loaded_chunks := 0
	for r in range(rows):
		for c in range(cols):
			var chunk_path := "res://assets/town/map_chunks/chunk_%d_%d.png" % [c, r]
			var tex := STM.load_tex(chunk_path)
			if tex == null:
				continue
			loaded_chunks += 1
			var sp := Sprite2D.new()
			sp.name = "MapChunk_%d_%d" % [c, r]
			sp.texture = tex
			sp.centered = false
			sp.position = Vector2(float(c * cw), float(r * ch))
			sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_ground.add_child(sp)

	if loaded_chunks == 0:
		var fallback := STM.load_tex("res://assets/town/town_base_map.jpg")
		if fallback != null:
			var bg := Sprite2D.new()
			bg.name = "TownBaseMap"
			bg.texture = fallback
			bg.centered = false
			bg.scale = Vector2(MAP_SCALE, MAP_SCALE)
			_ground.add_child(bg)


func _build_world_collisions() -> void:
	var walls := StaticBody2D.new()
	walls.name = "MapCollisions"
	walls.collision_layer = 1
	walls.collision_mask = 0
	_terrain.add_child(walls)

	# 1. South & Southeast Ocean Coastline (leaves sandy beach & wooden pier 0.87..0.94, 0.64..0.71 walkable)
	_add_poly(walls, "Col_SouthSea", [
		_n(0.0, 0.86), _n(0.24, 0.87), _n(0.38, 0.85), _n(0.52, 0.82),
		_n(0.64, 0.78), _n(0.68, 0.74), _n(0.76, 0.73), _n(0.84, 0.65),
		_n(0.93, 0.72), _n(0.96, 0.68), _n(0.90, 0.62), _n(0.97, 0.56),
		_n(1.0, 0.56), _n(1.0, 1.0), _n(0.0, 1.0)
	])

	# 2. East & Northeast Ocean Edge
	_add_poly(walls, "Col_EastSea", [
		_n(0.76, 0.0), _n(1.0, 0.0), _n(1.0, 0.56),
		_n(0.95, 0.45), _n(0.93, 0.34), _n(0.87, 0.22), _n(0.78, 0.12)
	])

	# 3. Waterfall & River (split cleanly above & below the Stone Arch Bridge at y = 0.53..0.59!)
	_add_poly(walls, "Col_RiverUpper", [
		_n(0.54, 0.0), _n(0.62, 0.0), _n(0.64, 0.24), _n(0.71, 0.38),
		_n(0.74, 0.52), _n(0.68, 0.52), _n(0.64, 0.40), _n(0.54, 0.28)
	])
	_add_poly(walls, "Col_RiverLower", [
		_n(0.68, 0.60), _n(0.75, 0.60), _n(0.77, 0.74), _n(0.66, 0.74)
	])
	# Stone Arch Bridge top & bottom parapets (keeps center crossing 0.68..0.76, 0.54..0.59 open)
	_add_poly(walls, "Col_BridgeTopRail", [_n(0.68, 0.525), _n(0.76, 0.525), _n(0.76, 0.542), _n(0.68, 0.542)])
	_add_poly(walls, "Col_BridgeBotRail", [_n(0.68, 0.588), _n(0.76, 0.588), _n(0.76, 0.605), _n(0.68, 0.605)])

	# 4. Plaza South Retaining Wall (leaves center beach stairs at x=0.47..0.50 & 0.57..0.60 open)
	_add_poly(walls, "Col_PlazaSouthWallL", [_n(0.32, 0.68), _n(0.45, 0.72), _n(0.45, 0.74), _n(0.32, 0.70)])
	_add_poly(walls, "Col_PlazaSouthWallR", [_n(0.51, 0.71), _n(0.56, 0.71), _n(0.56, 0.73), _n(0.51, 0.73)])

	# 5. Terrace Cliff Edges (leaves stone staircases at (0.17,0.25), (0.13,0.36), (0.26,0.37), (0.17,0.47) open)
	_add_poly(walls, "Col_TerraceWall1", [_n(0.02, 0.25), _n(0.14, 0.25), _n(0.14, 0.27), _n(0.02, 0.27)])
	_add_poly(walls, "Col_TerraceWall2", [_n(0.20, 0.23), _n(0.31, 0.24), _n(0.31, 0.26), _n(0.20, 0.25)])
	_add_poly(walls, "Col_TerraceWall3", [_n(0.04, 0.46), _n(0.14, 0.47), _n(0.14, 0.49), _n(0.04, 0.48)])
	_add_poly(walls, "Col_TerraceWall4", [_n(0.29, 0.36), _n(0.42, 0.31), _n(0.42, 0.34), _n(0.29, 0.38)])


func _add_poly(body: StaticBody2D, poly_name: String, pts: Array) -> void:
	var cp := CollisionPolygon2D.new()
	cp.name = poly_name
	cp.polygon = PackedVector2Array(pts)
	body.add_child(cp)


func _populate_objects() -> void:
	# 1. 左下角 · 渔屋家园
	_add_sliced("bldg_cottage", _n(0.12, 0.72), 1.15, 0.72)
	_add_sliced("nat_garden", _n(0.20, 0.65), 1.05, 0.80, false)
	_add_sliced("nat_fence_straight", _n(0.17, 0.61), 0.85, 0.80, false)
	_add_sliced("nat_palm", _n(0.35, 0.78), 1.00, 0.25)
	_add_sliced("nat_palm", _n(0.42, 0.77), 0.92, 0.25)

	# 2. 中央区域 · 小镇广场
	_add_sliced("prop_fountain", _n(0.50, 0.52), 1.08, 0.76, false)
	_add_sliced("bldg_clinic", _n(0.36, 0.45), 1.08, 0.74)
	_add_sliced("bldg_town_hall", _n(0.44, 0.40), 1.18, 0.74)
	_add_sliced("bldg_greenhouse", _n(0.56, 0.42), 1.08, 0.74)

	# 广场左右集市组团（摊位 + 木箱酒桶 + 复古路灯）
	_add_sliced("prop_stall_veg", _n(0.36, 0.56), 0.92, 0.76)
	_add_sliced("prop_crates_barrels", _n(0.33, 0.58), 0.68, 0.76, false)
	_add_sliced("prop_lamp", _n(0.39, 0.54), 0.78, 0.28, false)

	_add_sliced("prop_stall_seafood", _n(0.61, 0.55), 0.92, 0.76)
	_add_sliced("prop_crates_barrels", _n(0.64, 0.57), 0.68, 0.76, false)
	_add_sliced("prop_lamp", _n(0.58, 0.53), 0.78, 0.28, false)

	# 3. 左上梯田 · 山坡民居 + 松树花丛
	_add_sliced("bldg_hillside_house", _n(0.15, 0.16), 1.00, 0.74)
	_add_sliced("bldg_hillside_house", _n(0.11, 0.30), 1.00, 0.74)
	_add_sliced("bldg_hillside_house", _n(0.21, 0.40), 1.00, 0.74)
	for np in [_n(0.06, 0.18), _n(0.26, 0.14), _n(0.05, 0.34), _n(0.28, 0.28), _n(0.34, 0.25)]:
		_add_sliced("nat_pine_0", np, 0.95, 0.26)
	for nb in [_n(0.19, 0.18), _n(0.08, 0.33), _n(0.25, 0.42), _n(0.08, 0.68), _n(0.28, 0.66)]:
		_add_sliced("nat_bush_0", nb, 0.72, 0.72, false)

	# 4. 上方与右上 · 温泉与灯塔
	_add_sliced("prop_hotspring", _n(0.74, 0.20), 1.12, 0.76, false)
	_add_sliced("bldg_lighthouse", _n(0.88, 0.28), 1.15, 0.70)
	_add_sliced("nat_pine_1", _n(0.81, 0.19), 0.95, 0.26)
	_add_sliced("nat_rock_0", _n(0.92, 0.32), 0.85, 0.74, false)

	# 5. 右下角 · 渔港码头（吊车 + 木箱酒桶 + 路灯 + 停泊渔船）
	_add_sliced("prop_crane", _n(0.86, 0.55), 1.10, 0.45)
	_add_sliced("prop_crates_barrels", _n(0.82, 0.57), 0.82, 0.78, false)
	_add_sliced("prop_lamp", _n(0.88, 0.59), 0.78, 0.28, false)
	_add_sliced("prop_fishing_boat", _n(0.82, 0.72), 1.15, 0.75, false)


func _add_sliced(asset_name: String, pos: Vector2, sc: float, col_ratio: float, do_fade: bool = true) -> void:
	var tex := STM.load_tex("res://assets/town/sliced/%s.png" % asset_name)
	if tex == null:
		return
	var node := PrefabScene.instantiate()
	node.position = pos
	node.configure_sprite(tex, sc, col_ratio, do_fade)
	_ysort.add_child(node)


func _build_triggers() -> void:
	var zones := [
		{"name": "渔屋家园", "rect": Rect2(_n(0.02, 0.55), _n(0.32, 0.35))},
		{"name": "小镇中心", "rect": Rect2(_n(0.32, 0.36), _n(0.35, 0.34))},
		{"name": "山坡梯田", "rect": Rect2(_n(0.02, 0.05), _n(0.36, 0.48))},
		{"name": "后山温泉与灯塔", "rect": Rect2(_n(0.68, 0.08), _n(0.28, 0.30))},
		{"name": "渔港码头", "rect": Rect2(_n(0.75, 0.46), _n(0.24, 0.32))}
	]
	for z in zones:
		var a := Area2D.new()
		a.name = "Zone_" + z["name"]
		a.collision_layer = 8
		a.collision_mask = 2
		var cs := CollisionShape2D.new()
		var rect_s := RectangleShape2D.new()
		var r: Rect2 = z["rect"]
		rect_s.size = r.size
		cs.shape = rect_s
		cs.position = r.position + r.size * 0.5
		a.add_child(cs)
		var z_name: String = z["name"]
		a.body_entered.connect(func(b: Node2D) -> void:
			if b == _player and _current_zone != z_name:
				_current_zone = z_name
				if _hud != null:
					_hud.show_zone_banner(z_name)
		)
		_triggers.add_child(a)

	# 建筑门前 & 温泉交互提示
	var portals := [
		{"name": "玩家渔屋", "pos": _n(0.12, 0.74)},
		{"name": "市政厅", "pos": _n(0.44, 0.42)},
		{"name": "小镇诊所", "pos": _n(0.36, 0.47)},
		{"name": "玻璃温室", "pos": _n(0.56, 0.44)},
		{"name": "[E] 泡温泉", "pos": _n(0.74, 0.22)}
	]
	for p in portals:
		var pa := Area2D.new()
		pa.position = p["pos"]
		pa.collision_layer = 8
		pa.collision_mask = 2
		var cs := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = 56.0
		cs.shape = c
		pa.add_child(cs)
		var b_name: String = p["name"]
		pa.body_entered.connect(func(b: Node2D) -> void:
			if b == _player:
				_player.set_portal_prompt(b_name)
		)
		pa.body_exited.connect(func(b: Node2D) -> void:
			if b == _player and _player.active_portal_name == b_name:
				_player.set_portal_prompt("")
		)
		_triggers.add_child(pa)

	# 下方沙滩浅水区 & 贝壳拾取 (0.30~0.65, 0.76~0.85)
	var surf := Area2D.new()
	surf.name = "ShallowSurfZone"
	surf.collision_layer = 8
	surf.collision_mask = 2
	var scs := CollisionShape2D.new()
	var srect := RectangleShape2D.new()
	srect.size = _n(0.34, 0.06)
	scs.shape = srect
	scs.position = _n(0.47, 0.80)
	surf.add_child(scs)
	surf.body_entered.connect(func(b: Node2D) -> void:
		if b.has_method("set_shallow_surf"):
			b.set_shallow_surf(true)
	)
	surf.body_exited.connect(func(b: Node2D) -> void:
		if b.has_method("set_shallow_surf"):
			b.set_shallow_surf(false)
	)
	_triggers.add_child(surf)

	for pk in [
		{"id": "shell", "pos": _n(0.34, 0.81), "val": 15, "col": Color(0.96, 0.88, 0.78)},
		{"id": "starfish", "pos": _n(0.46, 0.79), "val": 25, "col": Color(0.95, 0.48, 0.28)},
		{"id": "shell", "pos": _n(0.58, 0.77), "val": 15, "col": Color(0.92, 0.82, 0.74)}
	]:
		_spawn_beach_pickup(pk["id"], pk["pos"], pk["val"], pk["col"])

	# 右下角木栈道尽头跳海触发器 (0.91, 0.68)
	var dive := Area2D.new()
	dive.name = "PierDiveTrigger"
	dive.position = _n(0.91, 0.68)
	dive.collision_layer = 8
	dive.collision_mask = 2
	var dcs := CollisionShape2D.new()
	var dc := CircleShape2D.new()
	dc.radius = 68.0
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
	_triggers.add_child(dive)


func _spawn_beach_pickup(item_id: String, pos: Vector2, val: int, col: Color) -> void:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 8
	area.collision_mask = 2
	var cs := CollisionShape2D.new()
	var circ := CircleShape2D.new()
	circ.radius = 24.0
	cs.shape = circ
	area.add_child(cs)
	area.draw.connect(func() -> void:
		if item_id == "starfish":
			for i in range(5):
				var ang := i * TAU / 5.0 - PI * 0.5
				area.draw_line(Vector2.ZERO, Vector2(cos(ang), sin(ang)) * 9.5, col, 3.2)
			area.draw_circle(Vector2.ZERO, 3.5, col)
		else:
			area.draw_circle(Vector2.ZERO, 7.5, col)
			area.draw_arc(Vector2.ZERO, 7.5, 0.0, TAU, 12, Color(0.45, 0.32, 0.22), 1.4)
	)
	area.body_entered.connect(func(body: Node2D) -> void:
		if body is Player2D:
			var stm := get_node_or_null("/root/SceneTransitionManager")
			if stm != null:
				stm.add_land_pickup(item_id, val)
			if _hud != null:
				_hud.add_coins(val)
			area.queue_free()
	)
	_ysort.add_child(area)


func _spawn_player_and_shiba() -> void:
	var map_px := Rect2(0.0, 0.0, MAP_W, MAP_H)
	var walkable_bounds := Rect2(Vector2(42, 42), Vector2(MAP_W - 84, MAP_H - 84))

	_player = Player2D.new()
	_player.name = "Protagonist"
	var stm := get_node_or_null("/root/SceneTransitionManager")
	var at_pier: bool = stm != null and bool(stm.spawn_at_pier_end)
	_player.position = _n(0.89, 0.65) if at_pier else _n(0.50, 0.58)
	_player.collision_layer = 2
	_player.collision_mask = 1
	_player.world_bounds = walkable_bounds
	_player.hud_ref = _hud

	var cam := Camera2D.new()
	cam.name = "FollowCamera"
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 5.5
	cam.limit_left = int(map_px.position.x)
	cam.limit_top = int(map_px.position.y)
	cam.limit_right = int(map_px.size.x)
	cam.limit_bottom = int(map_px.size.y)
	_player.add_child(cam)
	_ysort.add_child(_player)

	var shiba := ShibaFollower2D.new()
	shiba.name = "ShibaCompanion"
	shiba.position = _player.position + Vector2(-48.0, 20.0)
	shiba.collision_layer = 4
	shiba.collision_mask = 1
	shiba.world_bounds = walkable_bounds
	_ysort.add_child(shiba)
	shiba.set_target(_player)
	_player.shiba_ref = shiba

	if stm != null:
		stm.spawn_at_pier_end = false

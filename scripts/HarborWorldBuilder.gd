extends Node2D
class_name HarborWorldBuilder

## Assembles HarborStory 2D following godot-2d, godot-physics, and godot-animation standards:
## - BackgroundLayer (z_index = -10, non-YSort): base terrain, cliffs, steps, beach, sea, waterfall, lighthouse
## - WalkablePierLayer (z_index = 0, non-YSort): wooden pier planks & docked rowboat beneath actors
## - WorldEntities (Node2D, z_index = 2, y_sort_enabled = true):
##     * All buildings, fences, vegetable garden, trees, bushes, rocks, lamps, Protagonist, and Shiba
##     * Every Sprite2D / AnimatedSprite2D has its offset.y aligned so node origin (0, 0) sits on the ground-contact baseline
## - WorldCollisions (StaticBody2D, layer 1): 45-degree isometric CollisionPolygon2D ground footprints only
##   (roofs and tree canopies remain unblocked so actors walk naturally behind them with clean Y-Sort occlusion!)

const LAYER_SCALE := 1.25 # 1024x576 -> 1280x720 exact 5:4 scaling

# Isometric ground-contact Y-baseline adjustments (in raw 1024x576 sprite pixels above bbox bottom)
# cottage_00: shifts Y-Sort baseline to y=385px in 1280x720 so walking behind the cottage (y<280)
# occludes cleanly behind the roof, while walking in front of the porch & fishing rod (y>390) stays in front.
const PIVOT_Y_INSET := {
	"cottage_00": 70.0,
	"garden_fences_04": -10.0
}

# Sprites that have no walkable area behind them (cliff-top fences, backed garden, or flat ground flowers)
# and belong on GroundPropsLayer (z_index = 1) below actors so characters never clip behind them.
const GROUND_BACKED_SPRITES := {
	"garden_fences_00": true,
	"garden_fences_01": true,
	"garden_fences_03": true,
	"garden_fences_05": true,
	"foliage_props_15": true,
	"foliage_props_21": true,
	"foliage_props_22": true,
	"foliage_props_23": true,
	"foliage_props_24": true,
	"foliage_props_25": true,
	"foliage_props_27": true,
	"foliage_props_29": true
}

var _sway_shader: Shader
var _world_entities: Node2D
var _canvas_mod: CanvasModulate
var _time_mode: int = 0 # 0=Spring Afternoon, 1=Golden Sunset, 2=Cozy Lantern Dusk
const TIME_TINTS := [
	Color(1.0, 0.99, 0.97, 1.0),
	Color(1.0, 0.85, 0.70, 1.0),
	Color(0.60, 0.66, 0.82, 1.0)
]


func _ready() -> void:
	_sway_shader = load("res://shaders/foliage_sway_2d.gdshader")

	_canvas_mod = CanvasModulate.new()
	_canvas_mod.name = "AtmosphereTint"
	_canvas_mod.color = TIME_TINTS[0]
	add_child(_canvas_mod)

	_build_background_terrain()
	_build_world_entities()
	_build_isometric_collisions()
	_build_land_interactables()
	_build_player_and_shiba()

	var ambient := AmbientLife2D.new()
	ambient.name = "AmbientLife"
	add_child(ambient)

	var hud := get_node_or_null("MinimalHUD")
	if hud != null and hud.has_method("show_zone_banner"):
		hud.show_zone_banner("渔屋家园")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cycle_time") and _canvas_mod != null:
		_time_mode = (_time_mode + 1) % TIME_TINTS.size()
		var tw := create_tween()
		tw.tween_property(_canvas_mod, "color", TIME_TINTS[_time_mode], 0.85).set_ease(Tween.EASE_IN_OUT)


func _build_background_terrain() -> void:
	var bg_layer := Node2D.new()
	bg_layer.name = "BackgroundLayer"
	bg_layer.z_index = -10
	bg_layer.y_sort_enabled = false
	add_child(bg_layer)

	var bg_tex: Texture2D = load("res://assets/layers/bg_harbor_terrain.jpg")
	if bg_tex == null:
		return
	var bg := Sprite2D.new()
	bg.name = "BackgroundTerrain"
	bg.texture = bg_tex
	bg.centered = false
	bg.scale = Vector2(LAYER_SCALE, LAYER_SCALE)
	bg_layer.add_child(bg)


func _build_world_entities() -> void:
	# Walkable wooden pier & cliff-backed ground props (non-YSort, below WorldEntities)
	var pier_layer := Node2D.new()
	pier_layer.name = "WalkablePierLayer"
	pier_layer.z_index = 0
	pier_layer.y_sort_enabled = false
	add_child(pier_layer)

	var ground_props_layer := Node2D.new()
	ground_props_layer.name = "GroundPropsLayer"
	ground_props_layer.z_index = 1
	ground_props_layer.y_sort_enabled = false
	add_child(ground_props_layer)

	# Unified Y-Sort container for all grounded 2.5D entities
	_world_entities = Node2D.new()
	_world_entities.name = "WorldEntities"
	_world_entities.z_index = 2
	_world_entities.y_sort_enabled = true
	add_child(_world_entities)

	var manifest_path := "res://assets/layers/cropped/manifest.json"
	if not FileAccess.file_exists(manifest_path):
		push_warning("Cropped manifest missing: " + manifest_path)
		return

	var json_text := FileAccess.get_file_as_string(manifest_path)
	var items: Variant = JSON.parse_string(json_text)
	if not (items is Array):
		return

	for entry in items:
		var layer_name: String = entry["layer"]
		if layer_name == "characters":
			continue
		var res_path: String = entry["path"]
		var rx: float = float(entry["x"])
		var ry: float = float(entry["y"])
		var rw: float = float(entry["w"])
		var rh: float = float(entry["h"])

		var tex: Texture2D = load(res_path)
		if tex == null:
			continue

		var node_name := "%s_%02d" % [layer_name, int(entry["index"])]
		if node_name == "garden_fences_02":
			# Split C-shaped lookout + retaining wall fence into two independent sprites so the
			# upper-back lookout fence never occludes actors walking on the upper-right path.
			var split_y := 48.0
			var top_sp := Sprite2D.new()
			top_sp.name = "garden_fences_02_top"
			top_sp.texture = tex
			top_sp.region_enabled = true
			top_sp.region_rect = Rect2(0.0, 0.0, rw, split_y)
			top_sp.scale = Vector2(LAYER_SCALE, LAYER_SCALE)
			top_sp.centered = true
			top_sp.offset = Vector2(0.0, -split_y * 0.5)
			top_sp.position = Vector2((rx + rw * 0.5) * LAYER_SCALE, (ry + split_y) * LAYER_SCALE)
			ground_props_layer.add_child(top_sp)

			var bot_h := rh - split_y
			var bot_sp := Sprite2D.new()
			bot_sp.name = "garden_fences_02_bottom"
			bot_sp.texture = tex
			bot_sp.region_enabled = true
			bot_sp.region_rect = Rect2(0.0, split_y, rw, bot_h)
			bot_sp.scale = Vector2(LAYER_SCALE, LAYER_SCALE)
			bot_sp.centered = true
			bot_sp.offset = Vector2(0.0, -bot_h * 0.5)
			bot_sp.position = Vector2((rx + rw * 0.5) * LAYER_SCALE, (ry + rh) * LAYER_SCALE)
			_world_entities.add_child(bot_sp)
			continue

		if node_name == "foliage_props_26":
			# Split left flowering bush (solid collider) from right flat flower tuft (ground layer)
			# so walking next to the flowers never occludes the protagonist's torso/face.
			var split_x := 80.0
			var bush_sp := Sprite2D.new()
			bush_sp.name = "foliage_props_26_bush"
			bush_sp.texture = tex
			bush_sp.region_enabled = true
			bush_sp.region_rect = Rect2(0.0, 0.0, split_x, rh)
			bush_sp.scale = Vector2(LAYER_SCALE, LAYER_SCALE)
			bush_sp.centered = true
			bush_sp.offset = Vector2(0.0, -rh * 0.5)
			bush_sp.position = Vector2((rx + split_x * 0.5) * LAYER_SCALE, (ry + rh) * LAYER_SCALE)
			if _sway_shader != null:
				var mat := ShaderMaterial.new()
				mat.shader = _sway_shader
				mat.set_shader_parameter("sway_strength", 1.4)
				mat.set_shader_parameter("phase_offset", fmod(rx * 0.04 + ry * 0.02, TAU))
				bush_sp.material = mat
			_world_entities.add_child(bush_sp)

			var fl_w := rw - split_x
			var flower_sp := Sprite2D.new()
			flower_sp.name = "foliage_props_26_flowers"
			flower_sp.texture = tex
			flower_sp.region_enabled = true
			flower_sp.region_rect = Rect2(split_x, 0.0, fl_w, rh)
			flower_sp.scale = Vector2(LAYER_SCALE, LAYER_SCALE)
			flower_sp.centered = true
			flower_sp.offset = Vector2(0.0, -rh * 0.5)
			flower_sp.position = Vector2((rx + split_x + fl_w * 0.5) * LAYER_SCALE, (ry + rh) * LAYER_SCALE)
			ground_props_layer.add_child(flower_sp)
			continue

		var inset_y: float = float(PIVOT_Y_INSET.get(node_name, 0.0))

		var sp := Sprite2D.new()
		sp.name = node_name
		sp.texture = tex
		sp.scale = Vector2(LAYER_SCALE, LAYER_SCALE)
		# Align sprite offset.y upward so node origin (0, 0) sits precisely on the ground-contact baseline
		sp.centered = true
		sp.offset = Vector2(0.0, -rh * 0.5 + inset_y)
		sp.position = Vector2((rx + rw * 0.5) * LAYER_SCALE, (ry + rh - inset_y) * LAYER_SCALE)

		if layer_name == "pier_boat":
			pier_layer.add_child(sp)
		elif GROUND_BACKED_SPRITES.has(node_name):
			ground_props_layer.add_child(sp)
		else:
			# Apply gentle sea-breeze sway to tall trees & bushes (skip low rocks/lamps/fences)
			if layer_name == "foliage_props" and _sway_shader != null and rh >= 55.0 and rw >= 42.0:
				var mat := ShaderMaterial.new()
				mat.shader = _sway_shader
				mat.set_shader_parameter("sway_strength", 2.2 if rh > 95.0 else 1.4)
				mat.set_shader_parameter("phase_offset", fmod(rx * 0.04 + ry * 0.02, TAU))
				sp.material = mat
			_world_entities.add_child(sp)


func _build_isometric_collisions() -> void:
	var walls := StaticBody2D.new()
	walls.name = "WorldCollisions"
	walls.collision_layer = 1
	walls.collision_mask = 0
	add_child(walls)

	# 1. Cottage 45-degree isometric ground foundation + porch + fishing rod + doghouse
	# (roof above y=292 stays open so player walking on the rear upper path is cleanly occluded!)
	_add_collision_poly(walls, "Col_CottageBase", PackedVector2Array([
		Vector2(175, 368), Vector2(432, 292), Vector2(618, 386),
		Vector2(616, 418), Vector2(548, 446), Vector2(416, 476), Vector2(268, 456)
	]))

	# 2. Vegetable garden 45-degree isometric fenced ground perimeter + wheelbarrow + annex gap
	_add_collision_poly(walls, "Col_GardenBase", PackedVector2Array([
		Vector2(0, 364), Vector2(180, 392), Vector2(268, 412), Vector2(338, 514),
		Vector2(334, 560), Vector2(126, 646), Vector2(0, 600)
	]))

	# 3. Upper rocky cliff wall behind the upper path (leaves rear path behind cottage walkable)
	_add_collision_poly(walls, "Col_UpperCliff", PackedVector2Array([
		Vector2(-20, -20), Vector2(700, -20), Vector2(700, 178),
		Vector2(430, 212), Vector2(180, 272), Vector2(-20, 308)
	]))

	# 4. Waterfall & upper-right lighthouse cliff boundary (keeps Land player on shore)
	_add_collision_poly(walls, "Col_UpperRightSea", PackedVector2Array([
		Vector2(700, -20), Vector2(1300, -20), Vector2(1300, 480),
		Vector2(1015, 365), Vector2(985, 292), Vector2(855, 245),
		Vector2(770, 224), Vector2(700, 178)
	]))

	# 5. Mid-level stone retaining wall + wooden fence left of stairs (blocks vertical cliff drop)
	_add_collision_poly(walls, "Col_RetainingWallLeft", PackedVector2Array([
		Vector2(594, 274), Vector2(770, 326), Vector2(754, 356), Vector2(584, 306)
	]))

	# 6. Mid-level stone retaining wall right of stairs + north water pocket above right pier arm
	_add_collision_poly(walls, "Col_RetainingWallRight", PackedVector2Array([
		Vector2(864, 342), Vector2(1038, 365), Vector2(1245, 468),
		Vector2(1175, 496), Vector2(955, 434), Vector2(886, 420), Vector2(842, 384)
	]))

	# 7. Stone seawall (leaves beach access gap beside pier) + shallow water outer air wall (prevents accidental sea entry)
	_add_collision_poly(walls, "Col_Seawall", PackedVector2Array([
		Vector2(375, 740), Vector2(630, 592), Vector2(646, 612), Vector2(435, 740)
	]))
	_add_collision_poly(walls, "Col_ShallowWaterLimit", PackedVector2Array([
		Vector2(500, 740), Vector2(700, 586), Vector2(790, 622),
		Vector2(908, 542), Vector2(1152, 598), Vector2(1245, 522),
		Vector2(1300, 470), Vector2(1300, 760)
	]))

	# 8. Middle oak tree trunk isometric base (canopy above stays open for rear Y-Sort occlusion!)
	_add_collision_poly(walls, "Col_OakTrunk", PackedVector2Array([
		Vector2(638, 250), Vector2(666, 240), Vector2(688, 252), Vector2(662, 266)
	]))

	# 9. Pier wooden crates & barrels isometric bases
	_add_collision_poly(walls, "Col_PierCrates", PackedVector2Array([
		Vector2(870, 434), Vector2(952, 462), Vector2(930, 488), Vector2(852, 460)
	]))
	_add_collision_poly(walls, "Col_PierLeftCrate", PackedVector2Array([
		Vector2(706, 532), Vector2(746, 518), Vector2(768, 542), Vector2(732, 566)
	]))
	_add_collision_poly(walls, "Col_PierBarrels", PackedVector2Array([
		Vector2(1090, 488), Vector2(1165, 512), Vector2(1145, 538), Vector2(1070, 514)
	]))

	# 10. Cobble road mid-street lamp post base
	_add_collision_poly(walls, "Col_MidLampBase", PackedVector2Array([
		Vector2(572, 396), Vector2(592, 390), Vector2(604, 400), Vector2(584, 408)
	]))

	# 11. Walkable-area flowering bushes (foliage_props_18 & foliage_props_26)
	_add_collision_poly(walls, "Col_BushRetaining", PackedVector2Array([
		Vector2(640, 344), Vector2(686, 336), Vector2(724, 354),
		Vector2(716, 372), Vector2(656, 374), Vector2(638, 360)
	]))
	_add_collision_poly(walls, "Col_BushSouthRoad", PackedVector2Array([
		Vector2(316, 656), Vector2(368, 636), Vector2(416, 652),
		Vector2(412, 694), Vector2(354, 700), Vector2(314, 682)
	]))


func _build_player_and_shiba() -> void:
	var player := Player2D.new()
	player.name = "Protagonist"
	var sm := get_node_or_null("/root/SceneManager")
	var skey: String = str(sm.pending_spawn_key) if sm != null else "default"
	if skey == "from_town":
		player.position = Vector2(820, 295)
	elif skey == "from_interior":
		player.position = Vector2(495, 495)
	else:
		player.position = Vector2(641, 480)
	player.collision_layer = 2
	player.collision_mask = 1
	player.world_bounds = Rect2(44.0, 175.0, 1180.0, 515.0)

	var cam := Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = 1280
	cam.limit_bottom = 720
	player.add_child(cam)

	_world_entities.add_child(player)

	var shiba := ShibaFollower2D.new()
	shiba.name = "ShibaCompanion"
	if skey == "from_town":
		shiba.position = Vector2(780, 300)
	elif skey == "from_interior":
		shiba.position = Vector2(445, 510)
	else:
		shiba.position = Vector2(496, 548)
	shiba.collision_layer = 4
	shiba.collision_mask = 1
	shiba.world_bounds = Rect2(44.0, 175.0, 1180.0, 515.0)
	_world_entities.add_child(shiba)
	shiba.set_target(player)
	if sm != null:
		sm.pending_spawn_key = "default"

	player.shiba_ref = shiba
	player.hud_ref = get_node_or_null("MinimalHUD") as MinimalHarborHUD


func _build_land_interactables() -> void:
	# 1. Shallow beach surf splash zone (visual splash only, never triggers underwater transition)
	var surf := Area2D.new()
	surf.name = "ShallowSurfZone"
	surf.collision_layer = 8
	surf.collision_mask = 2
	add_child(surf)
	_add_area_poly(surf, "SurfPoly", PackedVector2Array([
		Vector2(470, 730), Vector2(655, 610), Vector2(695, 586),
		Vector2(710, 610), Vector2(525, 740)
	]))
	surf.body_entered.connect(func(body: Node2D) -> void:
		if body.has_method("set_shallow_surf"):
			body.set_shallow_surf(true)
	)
	surf.body_exited.connect(func(body: Node2D) -> void:
		if body.has_method("set_shallow_surf"):
			body.set_shallow_surf(false)
	)

	# 2. Beach pickups (shells & starfish)
	var pickups := [
		{"id": "shell", "pos": Vector2(545, 682), "val": 15, "col": Color(0.96, 0.88, 0.78)},
		{"id": "starfish", "pos": Vector2(615, 650), "val": 25, "col": Color(0.95, 0.48, 0.28)},
		{"id": "shell", "pos": Vector2(665, 622), "val": 15, "col": Color(0.92, 0.82, 0.74)}
	]
	for p in pickups:
		_spawn_beach_pickup(p["id"], p["pos"], p["val"], p["col"])

	# 3. Upper-right path ExitTrigger -> TownSquare (placed cleanly in walkable lookout path)
	var exit_town := Area2D.new()
	exit_town.name = "ExitToTownSquare"
	exit_town.position = Vector2(920, 302)
	exit_town.collision_layer = 8
	exit_town.collision_mask = 2
	var cs := CollisionShape2D.new()
	var circ := CircleShape2D.new()
	circ.radius = 54.0
	cs.shape = circ
	exit_town.add_child(cs)
	exit_town.draw.connect(func() -> void:
		exit_town.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.52))
		exit_town.draw_circle(Vector2.ZERO, 22.0, Color(1.0, 0.90, 0.48, 0.28))
		exit_town.draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 18, Color(1.0, 0.96, 0.72, 0.65), 2.0)
		exit_town.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	)
	var sm_script := preload("res://scripts/SceneManager.gd")
	exit_town.add_child(sm_script.make_exit_badge("前往小镇 ▸", Vector2(-50, -48)))
	exit_town.body_entered.connect(func(body: Node2D) -> void:
		if body is Player2D:
			var sm := get_node_or_null("/root/SceneManager")
			if sm != null and sm.can_trigger_exit():
				sm.go_to("TownSquare", "from_home")
	)
	add_child(exit_town)

	# 4. Cottage front porch door -> CottageInterior ([E] 进入渔屋)
	var door := Area2D.new()
	door.name = "EnterCottageDoor"
	door.position = Vector2(495, 472)
	door.collision_layer = 8
	door.collision_mask = 2
	var dcs := CollisionShape2D.new()
	var dc := CircleShape2D.new()
	dc.radius = 46.0
	dcs.shape = dc
	door.add_child(dcs)
	door.body_entered.connect(func(body: Node2D) -> void:
		if body is Player2D:
			body.set_portal_prompt("渔屋", func() -> void:
				var sm := get_node_or_null("/root/SceneManager")
				if sm != null and sm.can_trigger_exit():
					sm.go_to("CottageInterior", "from_outside")
			)
	)
	door.body_exited.connect(func(body: Node2D) -> void:
		if body is Player2D and body.active_portal_name == "渔屋":
			body.set_portal_prompt("")
	)
	add_child(door)


func _spawn_beach_pickup(item_id: String, pos: Vector2, val: int, col: Color) -> void:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 8
	area.collision_mask = 2
	var cs := CollisionShape2D.new()
	var circ := CircleShape2D.new()
	circ.radius = 20.0
	cs.shape = circ
	area.add_child(cs)
	area.draw.connect(func() -> void:
		if item_id == "starfish":
			for i in range(5):
				var ang := i * TAU / 5.0 - PI * 0.5
				area.draw_line(Vector2.ZERO, Vector2(cos(ang), sin(ang)) * 8.5, col, 3.2)
			area.draw_circle(Vector2.ZERO, 3.5, col)
		else:
			area.draw_circle(Vector2.ZERO, 6.5, col)
			area.draw_arc(Vector2.ZERO, 6.5, 0.0, TAU, 12, Color(0.45, 0.32, 0.22), 1.4)
	)
	area.body_entered.connect(func(body: Node2D) -> void:
		if body is Player2D:
			var stm := get_node_or_null("/root/SceneTransitionManager")
			if stm != null:
				stm.add_land_pickup(item_id, val)
			if body.hud_ref != null:
				body.hud_ref.add_coins(val)
			area.queue_free()
	)
	_world_entities.add_child(area)


func _add_area_poly(area: Area2D, poly_name: String, pts: PackedVector2Array) -> void:
	var cp := CollisionPolygon2D.new()
	cp.name = poly_name
	cp.polygon = pts
	area.add_child(cp)


func _add_collision_poly(body: StaticBody2D, poly_name: String, pts: PackedVector2Array) -> void:
	var cp := CollisionPolygon2D.new()
	cp.name = poly_name
	cp.polygon = pts
	body.add_child(cp)

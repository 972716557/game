extends Node2D
class_name TownObjectPrefab

## Reusable 2.5D Town Building / Prop Prefab:
## - Anchor at bottom-center (0, 0) for clean Y-Sort in YSortObjects
## - StaticBody2D collider covers ONLY the bottom ~1/3 foundation/trunk
## - Upper 2/3 OcclusionZone Area2D fades sprite alpha to 0.65 when Protagonist walks behind it

const INK := Color(0.227, 0.157, 0.118, 0.94)

@export var object_kind: String = "sprite" # "sprite", "town_hall", "clinic", "greenhouse", "fountain", "market_stall", "crane", "cargo_ship", "lighthouse", "mountain_house", "lamp"
@export var visual_size: Vector2 = Vector2(180, 160)
@export var base_collision_width: float = 140.0
@export var has_collision: bool = true
@export var fade_on_occlude: bool = true

var _visual_node: Node2D
var _sprite: Sprite2D
var _player_inside_zone: Node2D = null
var _is_faded: bool = false
var _fade_tween: Tween
var _time: float = 0.0


func configure_sprite(tex: Texture2D, scale_val: float = 1.0, col_width_ratio: float = 0.72, do_fade: bool = true) -> void:
	object_kind = "sprite"
	fade_on_occlude = do_fade
	if tex != null:
		var sz := tex.get_size() * scale_val
		visual_size = sz
		base_collision_width = sz.x * col_width_ratio
		_sprite = Sprite2D.new()
		_sprite.texture = tex
		_sprite.scale = Vector2(scale_val, scale_val)
		_sprite.centered = true
		_sprite.offset = Vector2(0.0, -tex.get_height() * 0.5)
		_visual_node = _sprite
		add_child(_sprite)


func configure_landmark(kind_name: String, sz: Vector2, col_w: float, do_fade: bool = true) -> void:
	object_kind = kind_name
	visual_size = sz
	base_collision_width = col_w
	fade_on_occlude = do_fade


static var _soft_shadow_tex: Texture2D = null

static func _get_soft_shadow_tex() -> Texture2D:
	if _soft_shadow_tex != null:
		return _soft_shadow_tex
	var w := 64
	var h := 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ny := (float(y) + 0.5) / float(h) * 2.0 - 1.0
		for x in range(w):
			var nx := (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var d := sqrt(nx * nx + ny * ny)
			var falloff := clampf(1.0 - d, 0.0, 1.0)
			var a := 0.24 * falloff * falloff * (3.0 - 2.0 * falloff)
			img.set_pixel(x, y, Color(0.11, 0.12, 0.15, a))
	_soft_shadow_tex = ImageTexture.create_from_image(img)
	return _soft_shadow_tex


func _ready() -> void:
	# Single-layer smooth feathered Contact Shadow (zero concentric rings)
	var shadow := Sprite2D.new()
	shadow.name = "ContactShadow"
	shadow.texture = _get_soft_shadow_tex()
	shadow.z_index = -1
	var rx := maxf(18.0, base_collision_width * 0.62)
	if object_kind == "sprite" and base_collision_width < visual_size.x * 0.45:
		rx = maxf(16.0, visual_size.x * 0.36)
	shadow.scale = Vector2((rx * 2.0) / 64.0, (rx * 0.68) / 32.0)
	shadow.position = Vector2(0.0, -2.0)
	add_child(shadow)

	if object_kind != "sprite":
		_visual_node = Node2D.new()
		_visual_node.draw.connect(_draw_landmark)
		add_child(_visual_node)

	# 1. Bottom 1/3 Base Collider
	if has_collision and base_collision_width > 4.0:
		var body := StaticBody2D.new()
		body.name = "BaseCollider"
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		var base_h := maxf(24.0, visual_size.y * 0.33)
		rect.size = Vector2(base_collision_width, base_h)
		cs.shape = rect
		cs.position = Vector2(0.0, -base_h * 0.5)
		body.add_child(cs)
		add_child(body)

	# 2. Upper 2/3 Occlusion Fade Area2D
	if fade_on_occlude and visual_size.y >= 80.0:
		var occ := Area2D.new()
		occ.name = "OcclusionZone"
		occ.collision_layer = 0
		occ.collision_mask = 2 # Player2D
		var ocs := CollisionShape2D.new()
		var orect := RectangleShape2D.new()
		var occ_h := visual_size.y * 0.72
		orect.size = Vector2(visual_size.x * 0.88, occ_h)
		ocs.shape = orect
		ocs.position = Vector2(0.0, -visual_size.y * 0.28 - occ_h * 0.5)
		occ.add_child(ocs)
		occ.body_entered.connect(func(b: Node2D) -> void:
			if b.name == "Protagonist":
				_player_inside_zone = b
		)
		occ.body_exited.connect(func(b: Node2D) -> void:
			if b == _player_inside_zone:
				_player_inside_zone = null
				_set_faded(false)
		)
		add_child(occ)


func _process(delta: float) -> void:
	_time += delta
	if _player_inside_zone != null and is_instance_valid(_player_inside_zone):
		_set_faded(_player_inside_zone.global_position.y < global_position.y)
	if object_kind in ["fountain", "lighthouse", "lamp", "cargo_ship"] and _visual_node != null:
		_visual_node.queue_redraw()


func _set_faded(faded: bool) -> void:
	if _is_faded == faded or _visual_node == null:
		return
	_is_faded = faded
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_visual_node, "modulate:a", 0.65 if faded else 1.0, 0.18).set_ease(Tween.EASE_OUT)


func _draw_landmark() -> void:
	var w := visual_size.x
	var h := visual_size.y
	var hw := w * 0.5

	# Contact shadow
	_visual_node.draw_set_transform(Vector2(0, -4), 0.0, Vector2(1.0, 0.35))
	_visual_node.draw_circle(Vector2.ZERO, hw * 0.88, Color(0.12, 0.14, 0.10, 0.25))
	_visual_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	match object_kind:
		"town_hall":
			_draw_building_box(-hw * 0.85, -h * 0.55, w * 0.85, h * 0.55, Color(0.93, 0.88, 0.76), Color(0.72, 0.34, 0.24), true)
			# Clock tower
			_visual_node.draw_rect(Rect2(-24, -h * 0.92, 48, h * 0.42), Color(0.90, 0.84, 0.72))
			_visual_node.draw_rect(Rect2(-24, -h * 0.92, 48, h * 0.42), INK, false, 2.5)
			_visual_node.draw_circle(Vector2(0, -h * 0.74), 13.0, Color(0.98, 0.96, 0.88))
			_visual_node.draw_arc(Vector2(0, -h * 0.74), 13.0, 0.0, TAU, 16, INK, 2.0)
			_visual_node.draw_colored_polygon(PackedVector2Array([Vector2(-30, -h * 0.92), Vector2(0, -h), Vector2(30, -h * 0.92)]), Color(0.32, 0.52, 0.64))
		"clinic":
			_draw_building_box(-hw * 0.8, -h * 0.55, w * 0.8, h * 0.55, Color(0.96, 0.95, 0.92), Color(0.36, 0.62, 0.54), false)
			# Red cross emblem
			_visual_node.draw_rect(Rect2(-5, -h * 0.44, 10, 26), Color(0.86, 0.26, 0.24))
			_visual_node.draw_rect(Rect2(-13, -h * 0.36, 26, 10), Color(0.86, 0.26, 0.24))
		"greenhouse":
			_draw_building_box(-hw * 0.82, -h * 0.52, w * 0.82, h * 0.52, Color(0.76, 0.92, 0.94, 0.88), Color(0.54, 0.82, 0.86, 0.90), false)
			for i in range(-2, 3):
				_visual_node.draw_line(Vector2(i * 34, -h * 0.52), Vector2(i * 34, 0), Color(0.32, 0.48, 0.46), 2.2)
		"mountain_house":
			_draw_building_box(-hw * 0.8, -h * 0.52, w * 0.8, h * 0.52, Color(0.86, 0.78, 0.66), Color(0.62, 0.42, 0.28), false)
		"fountain":
			_visual_node.draw_set_transform(Vector2(0, -18), 0.0, Vector2(1.0, 0.55))
			_visual_node.draw_circle(Vector2.ZERO, hw * 0.85, Color(0.74, 0.72, 0.68))
			_visual_node.draw_circle(Vector2.ZERO, hw * 0.70, Color(0.38, 0.74, 0.84))
			_visual_node.draw_arc(Vector2.ZERO, hw * 0.85, 0.0, TAU, 24, INK, 2.5)
			_visual_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_visual_node.draw_rect(Rect2(-12, -h * 0.72, 24, h * 0.52), Color(0.76, 0.74, 0.70))
			_visual_node.draw_rect(Rect2(-12, -h * 0.72, 24, h * 0.52), INK, false, 2.0)
			var spray := absf(sin(_time * 4.5)) * 12.0
			_visual_node.draw_circle(Vector2(-10, -h * 0.78 - spray), 5.0, Color(0.84, 0.96, 1.0, 0.8))
			_visual_node.draw_circle(Vector2(10, -h * 0.78 - spray), 5.0, Color(0.84, 0.96, 1.0, 0.8))
		"market_stall":
			_visual_node.draw_rect(Rect2(-hw * 0.85, -h * 0.42, w * 0.85, h * 0.42), Color(0.68, 0.48, 0.30))
			_visual_node.draw_rect(Rect2(-hw * 0.85, -h * 0.42, w * 0.85, h * 0.42), INK, false, 2.0)
			for i in range(4):
				var col := Color(0.88, 0.32, 0.24) if i % 2 == 0 else Color(0.96, 0.92, 0.80)
				_visual_node.draw_rect(Rect2(-hw * 0.9 + i * (w * 0.9 / 4.0), -h * 0.88, w * 0.9 / 4.0, h * 0.32), col)
		"crane":
			_visual_node.draw_rect(Rect2(-18, -h * 0.85, 36, h * 0.85), Color(0.72, 0.54, 0.24))
			_visual_node.draw_rect(Rect2(-18, -h * 0.85, 36, h * 0.85), INK, false, 2.5)
			_visual_node.draw_line(Vector2(0, -h * 0.82), Vector2(hw * 0.95, -h * 0.95), Color(0.78, 0.58, 0.26), 10.0)
			_visual_node.draw_line(Vector2(hw * 0.85, -h * 0.92), Vector2(hw * 0.85, -h * 0.35), INK, 2.5)
			_visual_node.draw_rect(Rect2(hw * 0.85 - 16, -h * 0.35, 32, 28), Color(0.66, 0.44, 0.26))
		"cargo_ship":
			var bob := sin(_time * 1.8) * 3.0
			var hull := PackedVector2Array([Vector2(-hw * 0.95, -28 + bob), Vector2(hw * 0.95, -28 + bob), Vector2(hw * 0.72, 4 + bob), Vector2(-hw * 0.72, 4 + bob)])
			_visual_node.draw_colored_polygon(hull, Color(0.54, 0.36, 0.22))
			_visual_node.draw_polyline(hull + PackedVector2Array([hull[0]]), INK, 2.5, true)
			_visual_node.draw_rect(Rect2(-38, -68 + bob, 76, 40), Color(0.88, 0.84, 0.76))
			_visual_node.draw_rect(Rect2(-38, -68 + bob, 76, 40), INK, false, 2.2)
			_visual_node.draw_line(Vector2(0, -68 + bob), Vector2(0, -h * 0.95 + bob), INK, 4.0)
		"lighthouse":
			for i in range(4):
				var y0 := -h * (float(i + 1) / 4.5)
				var y1 := -h * (float(i) / 4.5)
				var r0 := lerpf(hw * 0.55, hw * 0.28, float(i + 1) / 4.5)
				var r1 := lerpf(hw * 0.55, hw * 0.28, float(i) / 4.5)
				var col := Color(0.86, 0.28, 0.22) if i % 2 == 1 else Color(0.95, 0.92, 0.86)
				_visual_node.draw_colored_polygon(PackedVector2Array([Vector2(-r0, y0), Vector2(r0, y0), Vector2(r1, y1), Vector2(-r1, y1)]), col)
			_visual_node.draw_circle(Vector2(0, -h * 0.90), 16.0, Color(1.0, 0.92, 0.54, 0.85))
		"lamp":
			_visual_node.draw_rect(Rect2(-4, -h * 0.85, 8, h * 0.85), Color(0.28, 0.24, 0.22))
			_visual_node.draw_circle(Vector2(0, -h * 0.88), 16.0, Color(1.0, 0.86, 0.45, 0.30))
			_visual_node.draw_circle(Vector2(0, -h * 0.88), 7.0, Color(1.0, 0.92, 0.62))


func _draw_building_box(x: float, y: float, w: float, h: float, wall_col: Color, roof_col: Color, tall_roof: bool) -> void:
	_visual_node.draw_rect(Rect2(x, y, w, h), wall_col)
	_visual_node.draw_rect(Rect2(x, y, w, h), INK, false, 2.5)
	var peak := y - (h * 0.65 if tall_roof else h * 0.55)
	var roof := PackedVector2Array([Vector2(x - 10, y + 4), Vector2(x + w * 0.5, peak), Vector2(x + w + 10, y + 4)])
	_visual_node.draw_colored_polygon(roof, roof_col)
	_visual_node.draw_polyline(roof + PackedVector2Array([roof[0]]), INK, 2.5, true)
	# Door at bottom center
	_visual_node.draw_rect(Rect2(-16, -42, 32, 42), Color(0.46, 0.30, 0.18))
	_visual_node.draw_rect(Rect2(-16, -42, 32, 42), INK, false, 2.0)

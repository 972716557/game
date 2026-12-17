extends Node2D
class_name TownZoneBuilder

## Organic Coastal Peninsula & Crescent Fishbone Harbor Map Builder:
## 1. Dynamic Flowing Water Shader (flowing_water_2d.gdshader with TIME scrolling, FastNoiseLite
##    wave distortion/sparkles, and breathing shoreline foam) + 3D Elevated Wooden Bridges
##    (under-bridge water shadow, per-post Y-sorted railings, solid side guardrail colliders).
## 2. Building & Tree Grounding + Anti-Clipping Colliders: flush front-wall colliders (zero 27px
##    wall penetration), solid colliders on flower planters/barrels/notice boards/boats, split
##    Y-sorted fishbone_arch base pillars + z=10 overhead rib span, soft warm contact shadows.
## 3. Organic Peninsula Geography & Story Logic:
##    - No 4-sided rectangular stone wall cage or parallel horizontal ditches!
##    - Real curved Eastern Ocean Bay & sandy cove visible right from Town &的海滨小诊所.
##    - Stepped, irregular North Civic Bluff (Bank, Town Hall, Sea-View Clinic).
##    - ONE winding mountain-to-sea creek flowing from NW forest hills into the Eastern Ocean Bay.
##    - Rival Construction Plot sits directly across West Bridge Street from Grandfather's Tavern!
##    - Zone 2 Anglerfish Skull Fish Market & Boatyard sit directly on timber piers over harbor water!
## 4. Zero Grass Matrix Repetition: 3 spot-free watercolor grass variants + randomized GroundDetails.

const TILE_SIZE := 64
const STM := preload("res://scripts/SceneTransitionManager.gd")
const SM := preload("res://scripts/SceneManager.gd")
const ArtThemeRes := preload("res://scripts/ArtTheme.gd")
const NPCScene := preload("res://scenes/prefabs/TownNPC.tscn")
const WaterShader := preload("res://shaders/flowing_water_2d.gdshader")
const MeadowWashShader := preload("res://shaders/meadow_wash_2d.gdshader")
const OrganicEdgesShader := preload("res://shaders/organic_terrain_edges.gdshader")

@export var zone_id: String = "Zone1_OldMainStreet"

var _theme: Resource
var _water_layer: TileMapLayer
var _grass_base_layer: TileMapLayer
var _terrain_layer: TileMapLayer
var _bridge_layer: TileMapLayer
var _ground_details: Node2D
var _ysort: Node2D
var _player: Player2D

var _cols: int = 72
var _rows: int = 48
var _world_w: float = 4608.0
var _world_h: float = 3072.0

var _grid: PackedByteArray
var _bridge_mask: PackedByteArray # 1 where an elevated wooden bridge spans over flowing water
var _sub_x: PackedByteArray
var _sub_y: PackedByteArray
var _nat_tid: PackedInt32Array    # natural overlay layer tile per cell (-1 = none)
var _pav_tid: PackedInt32Array    # cobble / rigid layer tile per cell (-1 = none)
var _plz_tid: PackedInt32Array    # plaza slab layer tile per cell (-1 = none)
var _paved_layer: TileMapLayer
var _plaza_layer: TileMapLayer
var _base_tid: PackedInt32Array   # ground drawn under the overlay (-1 = open water)
var _wall_mask: PackedByteArray   # 1 where a curved retaining wall face covers the cell
var _cliff_face_tex: Texture2D
var _compound_probe_points: Dictionary = {}
var _cell_kind: PackedByteArray   # 0 natural edge, 128 dirt path, 255 paved (edge shader lookup)
var _grass_noise: FastNoiseLite

var _active_spot: Dictionary = {}
var _spot_signboard: CoastalSignboard2D
var _building_signs: Dictionary = {}
var _wayfinder_posts: Array[CoastalWayfinderPost2D] = []
var _glow_nodes: Array[Sprite2D] = []
var _smoke_emitters: Array[Dictionary] = []
var _seagull_system: CoastalSeagullSystem2D
var _swim_fish_system: CoastalSwimmingFishSystem2D
var _glow_time: float = 0.0
var _skirt_seq: int = 0
var _building_anchors: Dictionary = {}


## Renders weathered stone curbs around plazas/roads AND under-bridge water drop shadows!
class CurbAndBridgeShadowOverlay extends Node2D:
	var cols: int
	var rows: int
	var grid: PackedByteArray
	var bridge_mask: PackedByteArray
	var mode: int = 0 # 0 = bridge water shadow, 1 = stone curbs

	func _is_paved(t: int) -> bool:
		return t == ArtThemeRes.TILE_ROAD or t == ArtThemeRes.TILE_PLAZA

	func _draw() -> void:
		if mode == 0:
			var sh_col := Color(0.05, 0.12, 0.18, 0.36)
			for y in range(rows):
				for x in range(cols):
					var idx := y * cols + x
					if bridge_mask[idx] != 0 and grid[idx] == ArtThemeRes.TILE_WATER:
						draw_rect(Rect2(float(x * TILE_SIZE) + 7.0, float(y * TILE_SIZE) + 11.0, float(TILE_SIZE) + 5.0, float(TILE_SIZE) + 5.0), sh_col, true)
			return

		# Mode 1: Weathered rounded sandstone Curb stones along PLAZA / ROAD edges
		var curb_fill := Color(0.75, 0.69, 0.58, 0.90)
		var curb_hi := Color(0.84, 0.79, 0.68, 0.85)
		var curb_ink := Color(0.16, 0.13, 0.11, 0.46)
		var curb_shadow := Color(0.14, 0.13, 0.10, 0.18)

		for y in range(rows):
			for x in range(cols):
				var t: int = grid[y * cols + x]
				if not _is_paved(t):
					continue
				var px := float(x * TILE_SIZE)
				var py := float(y * TILE_SIZE)

				if y > 0 and not _is_paved(grid[(y - 1) * cols + x]) and grid[(y - 1) * cols + x] != ArtThemeRes.TILE_STAIRS and grid[(y - 1) * cols + x] != ArtThemeRes.TILE_PIER and bridge_mask[(y - 1) * cols + x] == 0:
					_draw_curb_strip(Vector2(px, py - 4.0), Vector2(TILE_SIZE, 8.0), true, curb_fill, curb_hi, curb_ink, curb_shadow)
				if y < rows - 1 and not _is_paved(grid[(y + 1) * cols + x]) and grid[(y + 1) * cols + x] != ArtThemeRes.TILE_STAIRS and grid[(y + 1) * cols + x] != ArtThemeRes.TILE_PIER and bridge_mask[(y + 1) * cols + x] == 0:
					_draw_curb_strip(Vector2(px, py + TILE_SIZE - 4.0), Vector2(TILE_SIZE, 8.0), true, curb_fill, curb_hi, curb_ink, curb_shadow)
				if x > 0 and not _is_paved(grid[y * cols + x - 1]) and grid[y * cols + x - 1] != ArtThemeRes.TILE_STAIRS and grid[y * cols + x - 1] != ArtThemeRes.TILE_PIER and bridge_mask[y * cols + x - 1] == 0:
					_draw_curb_strip(Vector2(px - 4.0, py), Vector2(8.0, TILE_SIZE), false, curb_fill, curb_hi, curb_ink, curb_shadow)
				if x < cols - 1 and not _is_paved(grid[y * cols + x + 1]) and grid[y * cols + x + 1] != ArtThemeRes.TILE_STAIRS and grid[y * cols + x + 1] != ArtThemeRes.TILE_PIER and bridge_mask[y * cols + x + 1] == 0:
					_draw_curb_strip(Vector2(px + TILE_SIZE - 4.0, py), Vector2(8.0, TILE_SIZE), false, curb_fill, curb_hi, curb_ink, curb_shadow)

	func _draw_curb_strip(pos: Vector2, sz: Vector2, horiz: bool, fill: Color, hi: Color, ink: Color, sh: Color) -> void:
		draw_rect(Rect2(pos + Vector2(1.5, 2.5), sz), sh, true)
		if horiz:
			for seg in range(3):
				var sx := pos.x + float(seg) * (sz.x / 3.0)
				var sw := (sz.x / 3.0) - 1.5
				var r := Rect2(sx + 0.75, pos.y, sw, sz.y)
				draw_rect(r, fill, true)
				draw_rect(Rect2(r.position, Vector2(r.size.x, 2.5)), hi, true)
				draw_rect(r, ink, false, 1.5)
		else:
			for seg in range(3):
				var sy := pos.y + float(seg) * (sz.y / 3.0)
				var sh_h := (sz.y / 3.0) - 1.5
				var r := Rect2(pos.x, sy + 0.75, sz.x, sh_h)
				draw_rect(r, fill, true)
				draw_rect(Rect2(r.position, Vector2(2.5, r.size.y)), hi, true)
				draw_rect(r, ink, false, 1.5)


## Individual Y-sorted wooden bridge post + single sagging rope span so characters sort accurately per post!
class BridgePostSegment2D extends Node2D:
	var has_rope_to_offset: bool = false
	var rope_delta: Vector2 = Vector2.ZERO

	func _draw() -> void:
		var post_col := Color(0.42, 0.29, 0.18)
		var cap_col := Color(0.56, 0.40, 0.26)
		var rope_col := Color(0.68, 0.57, 0.40)
		var ink := Color(0.14, 0.11, 0.09, 0.92)
		var sh := Color(0.10, 0.10, 0.12, 0.28)

		if has_rope_to_offset:
			var p0 := Vector2(0.0, -24.0)
			var p1 := rope_delta + Vector2(0.0, -24.0)
			var prev := p0
			for s in range(1, 7):
				var t := float(s) / 6.0
				var sag := sin(t * PI) * 6.0
				var cur := p0.lerp(p1, t) + Vector2(0.0, sag)
				draw_line(prev, cur, ink, 4.2)
				draw_line(prev, cur, rope_col, 2.2)
				prev = cur

		draw_circle(Vector2(2.0, 2.0), 6.5, sh)
		var r := Rect2(-5.5, -30.0, 11.0, 31.0)
		draw_rect(r, post_col, true)
		draw_rect(Rect2(-6.5, -33.0, 13.0, 5.0), cap_col, true)
		draw_rect(r, ink, false, 1.8)


## Hand-inked curved dry-stone retaining wall (replaces rigid 2-row TILE_CLIFF bars).
## The face is built from vertical quads hanging under a smooth top-edge spline, so the masonry stays
## upright in the 3/4 view while the wall sweeps in natural arcs and sinks into the slope at its ends.
class CurvedRetainingWall2D extends Node2D:
	var top_pts: PackedVector2Array = PackedVector2Array()  # world px, sampled along the top edge
	var heights: PackedFloat32Array = PackedFloat32Array()   # visible face height per sample
	var face_tex: Texture2D
	var tex_w: float = 256.0
	var tex_h: float = 128.0

	func _draw() -> void:
		var n := top_pts.size()
		if n < 2:
			return
		var ink := Color(0.14, 0.12, 0.10, 0.92)

		# 1. Soft contact shadow pooled on the lower ground along the wall foot
		for i in range(n - 1):
			var b0 := top_pts[i] + Vector2(0.0, heights[i])
			var b1 := top_pts[i + 1] + Vector2(0.0, heights[i + 1])
			var s0 := clampf(heights[i] / 96.0, 0.0, 1.0)
			var s1 := clampf(heights[i + 1] / 96.0, 0.0, 1.0)
			draw_polygon(
				PackedVector2Array([b0, b1, b1 + Vector2(10.0, 20.0 * s1), b0 + Vector2(10.0, 20.0 * s0)]),
				PackedColorArray([Color(0.08, 0.09, 0.07, 0.34 * s0), Color(0.08, 0.09, 0.07, 0.34 * s1), Color(0.08, 0.09, 0.07, 0.0), Color(0.08, 0.09, 0.07, 0.0)])
			)

		# 2. Upright masonry face; segments turning away from the camera are shaded darker
		var u_acc := 0.0
		for i in range(n - 1):
			var p0 := top_pts[i]
			var p1 := top_pts[i + 1]
			var seg := p1 - p0
			var seg_len := seg.length()
			var u0 := u_acc / tex_w
			u_acc += absf(seg.x) + absf(seg.y) * 0.35
			var u1 := u_acc / tex_w
			var h0 := heights[i]
			var h1 := heights[i + 1]
			if h0 < 0.5 and h1 < 0.5:
				continue
			var slope := seg.y / maxf(seg_len, 0.001)
			var shade := clampf(1.0 - absf(slope) * 0.32 + slope * 0.06, 0.70, 1.04)
			var c := Color(shade, shade * 0.99, shade * 0.97, 1.0)
			# Taller faces show the full texture; sunken ends reveal only the upper courses
			var v0 := clampf(h0 / tex_h, 0.0, 1.0)
			var v1 := clampf(h1 / tex_h, 0.0, 1.0)
			draw_primitive(
				PackedVector2Array([p0, p1, p1 + Vector2(0.0, h1), p0 + Vector2(0.0, h0)]),
				PackedColorArray([c, c, c * Color(0.86, 0.86, 0.86, 1.0), c * Color(0.86, 0.86, 0.86, 1.0)]),
				PackedVector2Array([Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, v1), Vector2(u0, v0)]),
				face_tex
			)

		# 3. Capstone lip + woodcut ink outlines (top edge, foot line, vertical end caps)
		var cap_hi := Color(0.80, 0.76, 0.66, 0.95)
		var top_line := PackedVector2Array()
		var foot_line := PackedVector2Array()
		for i in range(n):
			top_line.append(top_pts[i])
			foot_line.append(top_pts[i] + Vector2(0.0, heights[i]))
		var cap_line := PackedVector2Array()
		for i in range(n):
			cap_line.append(top_pts[i] + Vector2(0.0, 3.0))
		draw_polyline(cap_line, cap_hi, 4.0, true)
		draw_polyline(top_line, ink, 3.2, true)
		draw_polyline(foot_line, Color(ink.r, ink.g, ink.b, 0.55), 2.2, true)
		if heights[0] > 6.0:
			draw_line(top_pts[0], top_pts[0] + Vector2(0.0, heights[0]), ink, 3.0)
		if heights[n - 1] > 6.0:
			draw_line(top_pts[n - 1], top_pts[n - 1] + Vector2(0.0, heights[n - 1]), ink, 3.0)


## Low hand-inked wooden yard fence post + two rails to the next post. One node per post so every
## post Y-sorts individually against characters (like the bridge posts).
class FencePost2D extends Node2D:
	var to_next: Vector2 = Vector2.ZERO
	var has_next: bool = false
	var lean: float = 0.0

	func _draw() -> void:
		var wood := Color(0.48, 0.34, 0.22)
		var wood_hi := Color(0.62, 0.46, 0.30)
		var ink := Color(0.14, 0.11, 0.09, 0.94)
		var sh := Color(0.10, 0.10, 0.08, 0.26)
		if has_next:
			# soft shadow strip under the rails
			draw_line(Vector2(3.0, 3.0), to_next + Vector2(3.0, 3.0), sh, 6.0)
			for rail_y in [-22.0, -11.0]:
				var a := Vector2(0.0, rail_y)
				var b := to_next + Vector2(0.0, rail_y)
				draw_line(a, b, ink, 6.4)
				draw_line(a, b, wood, 3.8)
				draw_line(a + Vector2(0.0, -1.0), b + Vector2(0.0, -1.0), wood_hi, 1.2)
		draw_circle(Vector2(2.0, 2.0), 5.5, sh)
		var top := Vector2(lean, -31.0)
		var pts := PackedVector2Array([Vector2(-4.0, 1.0), Vector2(4.0, 1.0), top + Vector2(4.0, 2.0), top + Vector2(0.0, -2.5), top + Vector2(-4.0, 2.0)])
		draw_colored_polygon(pts, wood)
		draw_line(Vector2(-1.5, -2.0), top + Vector2(-1.5, 2.0), wood_hi, 1.4)
		pts.append(pts[0])
		draw_polyline(pts, ink, 1.8)


## Short 3-4 step stone flight set into a retaining-wall gap (cropped from the stair tile art).
class ShortStairs2D extends Node2D:
	var size_px: Vector2 = Vector2(116.0, 128.0)
	var stair_tex: Texture2D

	func _draw() -> void:
		var ink := Color(0.14, 0.12, 0.10, 0.92)
		# Foot shadow
		draw_rect(Rect2(Vector2(-4.0, size_px.y - 2.0), Vector2(size_px.x + 8.0, 12.0)), Color(0.08, 0.09, 0.07, 0.22), true)
		if stair_tex != null:
			# 4 treads from the lower 2/3 of the stair tile (keeps chunky steps instead of 12 thin ones)
			draw_texture_rect_region(stair_tex, Rect2(Vector2.ZERO, size_px), Rect2(Vector2(0.0, 72.0), Vector2(256.0, 116.0)))
		draw_rect(Rect2(Vector2.ZERO, size_px), ink, false, 2.4)


## Irregular hand-inked flagstones scattered where a slab path dissolves into a dirt trail.
class SteppingStones2D extends Node2D:
	var stones: Array = [] # [center Vector2, radius float, seed float]

	func _draw() -> void:
		var ink := Color(0.15, 0.13, 0.11, 0.85)
		for s in stones:
			var c: Vector2 = s[0]
			var r: float = s[1]
			var sd: float = s[2]
			var poly := PackedVector2Array()
			var n := 7
			for i in range(n):
				var ang := TAU * float(i) / float(n) + sd
				var rr := r * (0.78 + 0.22 * sin(sd * 7.0 + float(i) * 2.3))
				poly.append(c + Vector2(cos(ang) * rr, sin(ang) * rr * 0.62))
			var shade := 0.84 + 0.12 * sin(sd * 13.0)
			var shadow := PackedVector2Array()
			for p in poly:
				shadow.append(p + Vector2(2.0, 3.0))
			draw_colored_polygon(shadow, Color(0.10, 0.10, 0.08, 0.22))
			draw_colored_polygon(poly, Color(0.78 * shade, 0.73 * shade, 0.63 * shade))
			var hi := PackedVector2Array()
			for p in poly:
				hi.append(c + (p - c) * 0.55 + Vector2(-1.5, -1.5))
			draw_colored_polygon(hi, Color(0.86 * shade, 0.82 * shade, 0.72 * shade, 0.55))
			poly.append(poly[0])
			draw_polyline(poly, ink, 1.6, true)


func _ready() -> void:
	_theme = ArtThemeRes.get_active()
	_grass_noise = FastNoiseLite.new()
	_grass_noise.seed = 4091
	_grass_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_grass_noise.frequency = 0.09

	var effective_id := zone_id
	if zone_id == "Zone3_UptownCivic":
		effective_id = "Zone1_OldMainStreet"
	elif zone_id == "Zone4_SeawallBeach":
		effective_id = "Zone2_FishboneHarbor"

	var cfg := _build_region_data(effective_id)
	_build_layered_tilemaps(cfg)
	_build_retaining_walls(cfg)
	_build_perimeter_forest_colliders(cfg)
	_build_ground_details_layer(cfg)
	_build_ysort_world(cfg)
	_build_fences(cfg)
	_build_stepping_stones(cfg)
	_build_camera()
	_build_exits(cfg)
	_build_interact_spots(cfg)
	_build_lanterns(cfg)
	_build_living_atmosphere(cfg)

	var hud := get_node_or_null("MinimalHUD")
	if hud != null and hud.has_method("show_zone_banner"):
		hud.show_zone_banner(str(cfg.get("title", effective_id)))


func _process(delta: float) -> void:
	_glow_time += delta
	for i in range(_glow_nodes.size()):
		var g := _glow_nodes[i]
		var pulse := 0.88 + 0.12 * sin(_glow_time * 2.2 + float(i) * 1.3)
		g.modulate.a = _theme.lantern_color.a * pulse

	for em in _smoke_emitters:
		var origin: Vector2 = em["origin"]
		var puffs: Array = em["puffs"]
		var seed_off: float = em["seed"]
		for pi in range(puffs.size()):
			var sp: Sprite2D = puffs[pi]
			var ph := fmod(_glow_time * 0.26 + seed_off + float(pi) / float(puffs.size()), 1.0)
			var dx := ph * 28.0 + sin(ph * 5.2 + float(pi)) * (3.5 + ph * 7.0)
			var dy := -ph * 64.0
			sp.position = origin + Vector2(dx, dy)
			var sc := 0.22 + ph * 0.48
			sp.scale = Vector2(sc, sc * 0.84)
			sp.modulate.a = sin(ph * PI) * 0.36 * (1.0 - ph * 0.3)


func _unhandled_input(event: InputEvent) -> void:
	if _active_spot.is_empty():
		return
	var dm := get_node_or_null("/root/DialogueManager")
	if dm != null and bool(dm.is_active):
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_execute_spot_action(_active_spot)


func _cell_center(cx: float, cy: float) -> Vector2:
	return Vector2((cx + 0.5) * TILE_SIZE, (cy + 0.5) * TILE_SIZE)


## Exposed for Player2D surface-aware 44.1kHz footsteps ("stone", "wood", "grass", "sand")
func get_surface_at_world_pos(world_pos: Vector2) -> String:
	var cx := clampi(int(floor(world_pos.x / float(TILE_SIZE))), 0, _cols - 1)
	var cy := clampi(int(floor(world_pos.y / float(TILE_SIZE))), 0, _rows - 1)
	var idx := cy * _cols + cx
	if _bridge_mask[idx] != 0:
		return "wood"
	if _wall_mask[idx] != 0:
		return "stone"
	var tid: int = _grid[idx]
	match tid:
		ArtThemeRes.TILE_PIER:
			return "wood"
		ArtThemeRes.TILE_ROAD, ArtThemeRes.TILE_PLAZA, ArtThemeRes.TILE_STAIRS, ArtThemeRes.TILE_CLIFF:
			return "stone"
		ArtThemeRes.TILE_SAND, ArtThemeRes.TILE_RIVERBANK:
			return "sand"
		_:
			return "grass"


func has_active_interact_spot() -> bool:
	return not _active_spot.is_empty()


func claim_hooked_fish_species(bobber_world: Vector2) -> String:
	if _swim_fish_system != null and is_instance_valid(_swim_fish_system):
		return _swim_fish_system.claim_hooked_species_near(bobber_world)
	return ""


## Strict open-water proximity & cast-target finder for fishing:
## - Returns {} when standing on flat dry land (>2.05 tiles from open unbridged TILE_WATER).
## - Returns {"can_fish": true, "water_pos": Vector2, "cast_dir": Vector2} ONLY when standing
##   right beside open water (pier edge, bridge side, creek bank, beach surf, sea cove)!
func find_fishing_water_target(player_pos: Vector2, facing_dir: Vector2) -> Dictionary:
	var pcx := int(floor(player_pos.x / float(TILE_SIZE)))
	var pcy := int(floor(player_pos.y / float(TILE_SIZE)))
	if pcx < 0 or pcx >= _cols or pcy < 0 or pcy >= _rows:
		return {}

	# Step 1: Must have at least one open unbridged TILE_WATER cell within 2.05 tiles (~131px) of player's feet!
	var near_open_water := false
	for dy in range(-2, 3):
		var ny := pcy + dy
		if ny < 0 or ny >= _rows:
			continue
		for dx in range(-2, 3):
			var nx := pcx + dx
			if nx < 0 or nx >= _cols:
				continue
			var idx := ny * _cols + nx
			if _grid[idx] == ArtThemeRes.TILE_WATER and _bridge_mask[idx] == 0:
				var wcenter := _cell_center(float(nx), float(ny))
				if player_pos.distance_to(wcenter) <= 136.0:
					near_open_water = true
					break
		if near_open_water:
			break

	if not near_open_water:
		return {}

	# Step 2: Pick the best open-water landing spot (92..195px throw distance, surrounded by water, aligned with facing)
	var fdir := facing_dir.normalized() if facing_dir.length() > 0.05 else Vector2(1.0, 0.2).normalized()
	var best_score := -9999.0
	var best_pos := Vector2.ZERO
	var found := false

	for dy in range(-3, 4):
		var ny := pcy + dy
		if ny < 0 or ny >= _rows:
			continue
		for dx in range(-3, 4):
			var nx := pcx + dx
			if nx < 0 or nx >= _cols:
				continue
			var idx := ny * _cols + nx
			if _grid[idx] != ArtThemeRes.TILE_WATER or _bridge_mask[idx] != 0:
				continue
			var wpos := _cell_center(float(nx), float(ny))
			var to_w := wpos - player_pos
			var dist := to_w.length()
			if dist < 84.0 or dist > 205.0:
				continue

			# Count open-water neighbors so the bobber lands cleanly out in deep water away from mud/planks!
			var water_nb := 0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					if ox == 0 and oy == 0:
						continue
					var tx := clampi(nx + ox, 0, _cols - 1)
					var ty := clampi(ny + oy, 0, _rows - 1)
					if _grid[ty * _cols + tx] == ArtThemeRes.TILE_WATER and _bridge_mask[ty * _cols + tx] == 0:
						water_nb += 1

			# Reject if a cliff wall sits directly between the player and the water cell
			var mid_pt := player_pos.lerp(wpos, 0.5)
			var mcx := clampi(int(floor(mid_pt.x / float(TILE_SIZE))), 0, _cols - 1)
			var mcy := clampi(int(floor(mid_pt.y / float(TILE_SIZE))), 0, _rows - 1)
			if _grid[mcy * _cols + mcx] == ArtThemeRes.TILE_CLIFF or _wall_mask[mcy * _cols + mcx] != 0:
				continue

			var align := to_w.normalized().dot(fdir)
			var ideal_dist_bonus := 1.0 - absf(dist - 132.0) / 90.0
			var score := align * 2.6 + float(water_nb) * 0.35 + ideal_dist_bonus * 0.8
			if score > best_score:
				best_score = score
				best_pos = wpos
				found = true

	if not found:
		return {}

	return {
		"can_fish": true,
		"water_pos": best_pos,
		"cast_dir": (best_pos - player_pos).normalized()
	}


## Exposed for QAHarness (--autotest Test 4): walks from Town Hall terrace down stone stairs,
## across the wooden creek bridge, through Town Fountain Square onto Old Harbor Street!
func get_autotest_bridge_route() -> Array:
	if zone_id == "Zone2_FishboneHarbor" or zone_id == "Zone4_SeawallBeach":
		return [
			_cell_center(32.5, 5.5),
			_cell_center(32.5, 14.0),
			_cell_center(32.5, 23.5),
			_cell_center(41.5, 23.5)
		]
	return [
		_cell_center(34.5, 11.3),
		_cell_center(34.5, 12.4),
		_cell_center(34.5, 17.0),
		_cell_center(34.5, 22.0),
		_cell_center(34.5, 26.4),
		_cell_center(36.0, 29.0),
		_cell_center(30.0, 30.6),
		_cell_center(22.0, 30.6)
	]


## Exposed for QAHarness (--autotest Test 5): verifies building wall bases, foreground planters,
## and wooden bridge side railings physically block clipping!
func get_autotest_clip_probes() -> Array:
	var th_anchor: Vector2 = _building_anchors.get("town_hall", _cell_center(35.0, 8.0))
	var tav_anchor: Vector2 = _building_anchors.get("tavern_0star", _cell_center(17.5, 27.0))
	return [
		{
			"name": "TownHall_FrontWallBase",
			"start": th_anchor + Vector2(-42.0, 14.0),
			"dir": Vector2(0.0, -1.0),
			"max_advance": 14.0
		},
		{
			"name": "TownHall_ForegroundPlanter",
			"start": Vector2(_compound_probe_points.get("town_hall_planter", th_anchor + Vector2(-98.0, 8.0))) + Vector2(0.0, 20.0),
			"dir": Vector2(0.0, -1.0),
			"max_advance": 18.0
		},
		{
			"name": "CentralBridge_WestRailing",
			"start": Vector2(33.0 * TILE_SIZE + 28.0, 19.5 * TILE_SIZE),
			"dir": Vector2(-1.0, 0.0),
			"max_advance": 10.0
		},
		{
			"name": "GrandfatherTavern_FrontWall",
			"start": tav_anchor + Vector2(-30.0, 14.0),
			"dir": Vector2(0.0, -1.0),
			"max_advance": 14.0
		}
	]


func _init_grid(cols: int, rows: int, fill_tile: int) -> void:
	_cols = cols
	_rows = rows
	_world_w = float(cols * TILE_SIZE)
	_world_h = float(rows * TILE_SIZE)
	var total := cols * rows
	_grid = PackedByteArray(); _grid.resize(total); _grid.fill(fill_tile)
	_bridge_mask = PackedByteArray(); _bridge_mask.resize(total); _bridge_mask.fill(0)
	_sub_x = PackedByteArray(); _sub_x.resize(total); _sub_x.fill(0)
	_sub_y = PackedByteArray(); _sub_y.resize(total); _sub_y.fill(0)
	_wall_mask = PackedByteArray(); _wall_mask.resize(total); _wall_mask.fill(0)


func _paint_rect(x0: int, y0: int, w: int, h: int, tile_id: int) -> void:
	var x1 := mini(_cols, x0 + w)
	var y1 := mini(_rows, y0 + h)
	for y in range(maxi(0, y0), y1):
		var row_off := y * _cols
		for x in range(maxi(0, x0), x1):
			_grid[row_off + x] = tile_id


func _paint_rounded_plaza(x0: int, y0: int, w: int, h: int, tile_id: int, cut: int = 2) -> void:
	for dy in range(h):
		for dx in range(w):
			var corner_dist := mini(dx, w - 1 - dx) + mini(dy, h - 1 - dy)
			if corner_dist < cut:
				continue
			var x := x0 + dx
			var y := y0 + dy
			if x >= 0 and x < _cols and y >= 0 and y < _rows:
				_grid[y * _cols + x] = tile_id


func _paint_bridge_rect(x0: int, y0: int, w: int, h: int) -> void:
	var x1 := mini(_cols, x0 + w)
	var y1 := mini(_rows, y0 + h)
	for y in range(maxi(0, y0), y1):
		var row_off := y * _cols
		for x in range(maxi(0, x0), x1):
			_bridge_mask[row_off + x] = 1


func _paint_cliff_wall(x0: int, y_top: int, w: int) -> void:
	var x1 := mini(_cols, x0 + w)
	for dy in range(2):
		var y := y_top + dy
		if y < 0 or y >= _rows:
			continue
		var row_off := y * _cols
		for x in range(maxi(0, x0), x1):
			_grid[row_off + x] = ArtThemeRes.TILE_CLIFF
			_sub_y[row_off + x] = dy


func _paint_stone_stairs(x0: int, y_top: int) -> void:
	for dy in range(3):
		var y := y_top + dy
		if y < 0 or y >= _rows:
			continue
		var row_off := y * _cols
		for dx in range(4):
			var x := x0 + dx
			if x < 0 or x >= _cols:
				continue
			_grid[row_off + x] = ArtThemeRes.TILE_STAIRS
			_sub_x[row_off + x] = dx
			_sub_y[row_off + x] = dy


## ---------------------------------------------------------------------------
## Organic brush painting (paths / plazas / creeks follow smooth splines instead of rectangles)
## ---------------------------------------------------------------------------

## Uniform Catmull-Rom spline through tile-space control points, resampled every `step` tiles.
static func _catmull_rom(pts: Array, step: float = 0.2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cps: Array[Vector2] = []
	for p in pts:
		cps.append(Vector2(float(p[0]), float(p[1])))
	if cps.size() < 2:
		if cps.size() == 1:
			out.append(cps[0])
		return out
	for i in range(cps.size() - 1):
		var p0: Vector2 = cps[maxi(i - 1, 0)]
		var p1: Vector2 = cps[i]
		var p2: Vector2 = cps[i + 1]
		var p3: Vector2 = cps[mini(i + 2, cps.size() - 1)]
		var seg_len := p1.distance_to(p2)
		var steps := maxi(2, int(ceil(seg_len / step)))
		for s in range(steps):
			var t := float(s) / float(steps)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(cps[cps.size() - 1])
	return out


## Paints every cell whose centre lies within `radius` tiles of the spline. Water / bridges / stairs /
## piers are protected unless `tile_id` is water itself.
func _paint_path(pts: Array, radius: float, tile_id: int) -> void:
	var samples := _catmull_rom(pts, 0.2)
	var r2 := radius * radius
	var ri := int(ceil(radius)) + 1
	for sp in samples:
		var cx := int(floor(sp.x))
		var cy := int(floor(sp.y))
		for y in range(cy - ri, cy + ri + 1):
			if y < 0 or y >= _rows:
				continue
			for x in range(cx - ri, cx + ri + 1):
				if x < 0 or x >= _cols:
					continue
				var d := Vector2(float(x) + 0.5, float(y) + 0.5) - sp
				if d.length_squared() > r2:
					continue
				_paint_cell_protected(x, y, tile_id)


func _paint_ellipse(cx: float, cy: float, rx: float, ry: float, tile_id: int) -> void:
	for y in range(int(floor(cy - ry)) - 1, int(ceil(cy + ry)) + 1):
		if y < 0 or y >= _rows:
			continue
		for x in range(int(floor(cx - rx)) - 1, int(ceil(cx + rx)) + 1):
			if x < 0 or x >= _cols:
				continue
			var nx := (float(x) + 0.5 - cx) / rx
			var ny := (float(y) + 0.5 - cy) / ry
			if nx * nx + ny * ny <= 1.0:
				_paint_cell_protected(x, y, tile_id)


func _paint_cell_protected(x: int, y: int, tile_id: int) -> void:
	var idx := y * _cols + x
	var cur: int = _grid[idx]
	if tile_id != ArtThemeRes.TILE_WATER:
		if cur == ArtThemeRes.TILE_WATER or cur == ArtThemeRes.TILE_STAIRS or cur == ArtThemeRes.TILE_PIER or _bridge_mask[idx] != 0:
			return
		# Dirt never overwrites paving; paving may overwrite dirt
		if tile_id == ArtThemeRes.TILE_SOIL and _is_paved_tid(cur):
			return
	_grid[idx] = tile_id


## ---------------------------------------------------------------------------
## Curved retaining walls
## ---------------------------------------------------------------------------

## Samples a wall's top edge in world px. cfg: {"pts": [[x,y]...] (tile coords of the TOP edge),
## "height": px, "taper_start": bool, "taper_end": bool, "taper_len": tiles}
func _sample_wall(wcfg: Dictionary) -> Dictionary:
	var tile_samples := _catmull_rom(wcfg["pts"], 0.18)
	var full_h := float(wcfg.get("height", 128.0))
	var taper_len := float(wcfg.get("taper_len", 2.6)) * TILE_SIZE
	var t_start := bool(wcfg.get("taper_start", false))
	var t_end := bool(wcfg.get("taper_end", false))
	var pts := PackedVector2Array()
	var arc := PackedFloat32Array()
	var acc := 0.0
	for i in range(tile_samples.size()):
		var wp := tile_samples[i] * float(TILE_SIZE)
		if i > 0:
			acc += wp.distance_to(pts[i - 1])
		pts.append(wp)
		arc.append(acc)
	var heights := PackedFloat32Array()
	heights.resize(pts.size())
	for i in range(pts.size()):
		var f := 1.0
		if t_start:
			f = minf(f, smoothstep(0.0, 1.0, arc[i] / taper_len))
		if t_end:
			f = minf(f, smoothstep(0.0, 1.0, (acc - arc[i]) / taper_len))
		heights[i] = full_h * f
	return {"pts": pts, "heights": heights}


func _wall_top_y_at(wcfg: Dictionary, tile_x: float) -> float:
	var samples := _catmull_rom(wcfg["pts"], 0.18)
	var best := 1e9
	var best_y := -1.0
	for sp in samples:
		var d := absf(sp.x - tile_x)
		if d < best:
			best = d
			best_y = sp.y
	return best_y


func _get_cliff_face_texture() -> Texture2D:
	if _cliff_face_tex != null:
		return _cliff_face_tex
	var atlas: Texture2D = STM.load_tex(_theme.tileset_atlas_path)
	if atlas == null:
		return null
	var img := atlas.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	var region := img.get_region(Rect2i(12 * TILE_SIZE, 4 * TILE_SIZE, 4 * TILE_SIZE, 2 * TILE_SIZE))
	region.convert(Image.FORMAT_RGBA8)
	_cliff_face_tex = ImageTexture.create_from_image(region)
	return _cliff_face_tex


func _build_retaining_walls(cfg: Dictionary) -> void:
	var walls: Array = cfg.get("walls", [])
	if walls.is_empty() and cfg.get("short_stairs", []).is_empty():
		return
	var root := Node2D.new()
	root.name = "RetainingWalls"
	root.z_index = -14
	add_child(root)
	var body := StaticBody2D.new()
	body.name = "RetainingWallCollisions"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var face := _get_cliff_face_texture()

	var stair_img_tex: Texture2D = null
	var atlas: Texture2D = STM.load_tex(_theme.tileset_atlas_path)
	if atlas != null:
		var aimg := atlas.get_image()
		if aimg != null:
			if aimg.is_compressed():
				aimg.decompress()
			var sreg := aimg.get_region(Rect2i(0, 8 * TILE_SIZE, 4 * TILE_SIZE, 3 * TILE_SIZE))
			sreg.convert(Image.FORMAT_RGBA8)
			stair_img_tex = ImageTexture.create_from_image(sreg)
	for st in cfg.get("short_stairs", []):
		var ss := ShortStairs2D.new()
		ss.name = "ShortStairs_%d_%d" % [int(float(st["x"]) * 10.0), int(float(st["y"]) * 10.0)]
		ss.position = Vector2(float(st["x"]), float(st["y"])) * float(TILE_SIZE)
		ss.size_px = Vector2(float(st["w"]), float(st["h"])) * float(TILE_SIZE)
		ss.stair_tex = stair_img_tex
		root.add_child(ss)

	var wi := 0
	for wcfg in walls:
		var sm := _sample_wall(wcfg)
		var pts: PackedVector2Array = sm["pts"]
		var hs: PackedFloat32Array = sm["heights"]
		var wall := CurvedRetainingWall2D.new()
		wall.name = "Wall_%d" % wi
		wall.top_pts = pts
		wall.heights = hs
		wall.face_tex = face
		wall.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		wall.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		root.add_child(wall)

		# Solid band between the top edge and the wall foot (only where the face is tall enough to block)
		if bool(wcfg.get("solid", true)):
			var poly := PackedVector2Array()
			for i in range(pts.size()):
				poly.append(pts[i] + Vector2(0.0, -6.0))
			for i in range(pts.size() - 1, -1, -1):
				poly.append(pts[i] + Vector2(0.0, maxf(hs[i] - 4.0, 10.0)))
			var cp := CollisionPolygon2D.new()
			cp.name = "WallCollider_%d" % wi
			cp.polygon = poly
			cp.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
			body.add_child(cp)

		# Mark covered cells so footsteps / fishing line-of-sight treat the wall as stone
		for i in range(0, pts.size(), 2):
			if hs[i] < 24.0:
				continue
			var cx := int(floor(pts[i].x / TILE_SIZE))
			var cy0 := int(floor(pts[i].y / TILE_SIZE))
			var cy1 := int(floor((pts[i].y + hs[i] - 2.0) / TILE_SIZE))
			for cy in range(cy0, cy1 + 1):
				if cx >= 0 and cx < _cols and cy >= 0 and cy < _rows:
					_wall_mask[cy * _cols + cx] = 1
		wi += 1


## ---------------------------------------------------------------------------
## Hillside compound kit (院落组团): back terrace walls + side short stairs + curved yard fence
## + slab apron / fork into stepping-stone dirt trail + wall-hugging clutter clusters.
## ---------------------------------------------------------------------------

static func _spline_y_at(pts: Array, x: float) -> float:
	var samples := _catmull_rom(pts, 0.15)
	var best := 1e9
	var best_y := 0.0
	for sp in samples:
		var d := absf(sp.x - x)
		if d < best:
			best = d
			best_y = sp.y
	return best_y


## Prop "cell" coordinates are cell indices (+0.5 applied later); compound maths uses continuous tiles.
static func _pc(x: float, y: float) -> Array:
	return [x - 0.5, y - 0.5]


## b: building cfg. o keys:
##  lane_pts / lane_r  : front slab or cobble lane the yard opens onto
##  stair_x / stair_top: left edge + top of the 2-tile wall gap holding the short side stairs
##  fork_pts           : dirt trail from the lane fork up to the stair foot
##  hill_pts           : dirt trail from the stair head winding up the hill
##  door_dx            : door offset from footprint centre (tiles)
##  compact            : narrow building -> lighter clutter
func _hillside_compound(b: Dictionary, o: Dictionary, ctx: Dictionary) -> void:
	var walls: Array = ctx["walls"]
	var props: Array = ctx["props"]
	var fences: Array = ctx["fences"]
	var stones: Array = ctx["stones"]
	var stairs: Array = ctx["stairs"]
	var D := ArtThemeRes.TILE_SOIL
	var Z := ArtThemeRes.TILE_PLAZA

	var L := float(b["cell"][0])
	var fw := float(b["footprint"][0])
	var R := L + fw
	var ay := float(b["cell"][1]) + float(b["footprint"][1])
	var cx := (L + R) * 0.5
	var door_x := cx + float(o.get("door_dx", 0.0))
	var lane_pts: Array = o["lane_pts"]
	var lane_r := float(o.get("lane_r", 1.0))
	var compact := bool(o.get("compact", fw <= 5.0))
	b["compound"] = true
	var lane_y_door := _spline_y_at(lane_pts, door_x)

	# 1. Slab door apron flowing down into the lane (curb-ringed by the plaza layer)
	_paint_ellipse(door_x, ay + 0.5, 1.45, 0.62, Z)
	_paint_path([[door_x, ay + 0.3], [door_x, lane_y_door]], 1.0, Z)

	# 2. Dirt fork: lane -> stair foot (stepping stones where slabs dissolve into dirt)
	var fork_pts: Array = o.get("fork_pts", [])
	if fork_pts.size() >= 2:
		_paint_path(fork_pts, 0.95, D)
		var fs := _catmull_rom(fork_pts, 0.55)
		var seed_f := L * 1.37
		for i in range(mini(fs.size(), 5)):
			var jitter := Vector2(sin(seed_f + float(i) * 2.1) * 0.28, cos(seed_f + float(i) * 1.7) * 0.18)
			var sp: Vector2 = fs[i] + jitter
			stones.append([sp.x, sp.y, 15.0 - float(i) * 1.2, seed_f + float(i)])
			if i < 2:
				var side := Vector2(0.55 if i % 2 == 0 else -0.5, 0.15)
				stones.append([sp.x + side.x, sp.y + side.y, 10.0, seed_f + float(i) + 0.5])

	# 3. Short side stairs in the back-wall gap + trail winding up the hill
	if o.has("stair_x"):
		var sx := float(o["stair_x"])
		var st := float(o["stair_top"])
		stairs.append({"x": sx, "y": st, "w": float(o.get("stair_w", 1.8)), "h": 2.0})
		var hill_pts: Array = o.get("hill_pts", [])
		if hill_pts.size() >= 2:
			_paint_path(hill_pts, 0.95, D)
			var hs := _catmull_rom(hill_pts, 0.7)
			for i in range(mini(hs.size(), 3)):
				var hp: Vector2 = hs[i]
				stones.append([hp.x + sin(float(i) + sx) * 0.25, hp.y, 12.0, sx + float(i) * 3.1])
		props.append({"kind": "boulder", "cell": _pc(sx + float(o.get("stair_w", 1.8)) + 0.75, st - 0.25), "width": 78.0, "flip": true})
		props.append({"kind": "flowers", "cell": _pc(sx - 0.55, st + 2.35), "width": 72.0})

	# 4. Lower planted terrace step at the back-left (高低错落)
	walls.append({"pts": [[L - 2.9, ay - 2.5], [L - 1.7, ay - 2.2], [L - 0.2, ay - 2.0]], "height": 72.0, "taper_start": true, "taper_len": 0.9})
	props.append({"kind": "bush", "cell": _pc(L - 1.6, ay - 2.35), "width": 104.0})
	props.append({"kind": "flowers", "cell": _pc(L - 2.6, ay - 2.55), "width": 70.0, "flip": true})

	# 5. Low curved yard fence following the lane, open only at the door steps
	var fence_y := func(x: float) -> float: return _spline_y_at(lane_pts, x) - lane_r - 0.22
	var left_run: Array = [[L - 1.15, ay - 0.75]]
	var x := L - 1.25
	while x < door_x - 1.15:
		left_run.append([x, fence_y.call(x)])
		x += 0.85
	left_run.append([door_x - 1.15, fence_y.call(door_x - 1.15)])
	fences.append(left_run)
	var right_run: Array = []
	x = door_x + 1.15
	while x < R + 0.6:
		right_run.append([x, fence_y.call(x)])
		x += 0.85
	right_run.append([R + 0.6, fence_y.call(R + 0.6)])
	right_run.append([R + 0.65, ay - 0.35])
	fences.append(right_run)

	# 6. Wall-hugging clutter clusters
	# Left corner: firewood, barrels, bicycle, low flowers + ivy climbing the facade
	props.append({"kind": "firewood", "cell": _pc(L + 0.6, ay + 0.05), "width": 92.0})
	props.append({"kind": "barrels", "cell": _pc(L - 0.35, ay + 0.3), "width": 78.0})
	props.append({"kind": "flowers", "cell": _pc(L - 0.55, ay + 1.0), "width": 76.0})
	props.append({"kind": "ivy", "cell": _pc(L + 0.3, ay + 0.03), "width": 74.0})
	if compact:
		props.append({"kind": "bicycle", "cell": _pc(L - 1.15, ay + 0.15), "width": 88.0, "flip": true})
	else:
		props.append({"kind": "bicycle", "cell": _pc(L + 1.55, ay + 0.5), "width": 90.0})
	# Door: planters flanking the steps, potted herbs
	var pl_l := _pc(door_x - 1.02, ay + 0.42)
	props.append({"kind": "planter", "cell": pl_l, "width": 78.0})
	props.append({"kind": "planter", "cell": _pc(door_x + 1.02, ay + 0.42), "width": 78.0, "flip": true})
	if not compact:
		props.append({"kind": "pots", "cell": _pc(door_x + 1.75, ay + 0.28), "width": 54.0})
	_compound_probe_points[str(b["key"]) + "_planter"] = _cell_center(float(pl_l[0]), float(pl_l[1]))
	# Side porch: bench under the eaves + notice board by the fence
	props.append({"kind": "bench", "cell": _pc(R - 0.55, ay + 0.35), "width": 84.0, "flip": true})
	props.append({"kind": "notice_board", "cell": _pc(R + 0.05, ay + 1.0), "width": 74.0})
	props.append({"kind": "flowers", "cell": _pc(R + 0.2, fence_y.call(R + 0.2) - 0.25), "width": 70.0})
	# Outside: twisted pine at the trail bend
	if fork_pts.size() >= 2:
		var bend: Array = fork_pts[fork_pts.size() / 2]
		props.append({"kind": "tree", "cell": _pc(float(bend[0]) + 1.35, float(bend[1]) + 0.2), "width": 196.0})


func _build_fences(cfg: Dictionary) -> void:
	var runs: Array = cfg.get("fences", [])
	if runs.is_empty():
		return
	var body := StaticBody2D.new()
	body.name = "YardFenceCollisions"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var ri := 0
	for run in runs:
		var raw := PackedVector2Array()
		for p in run:
			raw.append(Vector2(float(p[0]), float(p[1])) * float(TILE_SIZE))
		var pts := PackedVector2Array()
		for i in range(raw.size()):
			if i > 0:
				var seg := raw[i] - raw[i - 1]
				# vertical runs need denser posts (foreshortened in 3/4 view)
				var step_px := lerpf(56.0, 42.0, clampf(absf(seg.normalized().y), 0.0, 1.0))
				var n_sub := int(floor(seg.length() / step_px))
				for k in range(1, n_sub):
					pts.append(raw[i - 1] + seg * (float(k) / float(n_sub)))
			pts.append(raw[i])
		for i in range(pts.size()):
			var post := FencePost2D.new()
			post.name = "FencePost_%d_%d" % [ri, i]
			post.position = pts[i]
			post.lean = sin(float(i) * 2.7 + float(ri)) * 1.6
			if i < pts.size() - 1:
				post.has_next = true
				post.to_next = pts[i + 1] - pts[i]
				var cs := CollisionShape2D.new()
				var seg := SegmentShape2D.new()
				seg.a = pts[i] + Vector2(0.0, -4.0)
				seg.b = pts[i + 1] + Vector2(0.0, -4.0)
				cs.shape = seg
				body.add_child(cs)
			_ysort.add_child(post)
		ri += 1


func _build_stepping_stones(cfg: Dictionary) -> void:
	var st: Array = cfg.get("stepping_stones", [])
	if st.is_empty():
		return
	var node := SteppingStones2D.new()
	node.name = "SteppingStones"
	node.z_index = -15
	for s in st:
		node.stones.append([Vector2(float(s[0]), float(s[1])) * float(TILE_SIZE), float(s[2]), float(s[3])])
	add_child(node)


## Automatically rims all WATER <-> GRASS/SOIL edges with sloped pebble-earth RIVERBANK!
func _auto_rim_riverbanks() -> void:
	var to_bank: Array[int] = []
	for y in range(_rows):
		for x in range(_cols):
			var idx := y * _cols + x
			if _grid[idx] != ArtThemeRes.TILE_GRASS and _grid[idx] != ArtThemeRes.TILE_SOIL:
				continue
			var near_water := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := x + dx
					var ny := y + dy
					if nx >= 0 and nx < _cols and ny >= 0 and ny < _rows:
						if _grid[ny * _cols + nx] == ArtThemeRes.TILE_WATER:
							near_water = true
							break
				if near_water:
					break
			if near_water:
				to_bank.append(idx)
	for idx in to_bank:
		_grid[idx] = ArtThemeRes.TILE_RIVERBANK

	# Smooth out any isolated 1-tile grass notches pinched on >=3 sides by riverbank!
	var fill_notches: Array[int] = []
	for y in range(1, _rows - 1):
		for x in range(1, _cols - 1):
			var idx := y * _cols + x
			if _grid[idx] != ArtThemeRes.TILE_GRASS:
				continue
			var rb_neighbors := 0
			for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if _grid[(y + off.y) * _cols + (x + off.x)] == ArtThemeRes.TILE_RIVERBANK:
					rb_neighbors += 1
			if rb_neighbors >= 3:
				fill_notches.append(idx)
	for idx in fill_notches:
		_grid[idx] = ArtThemeRes.TILE_RIVERBANK


func _is_paved_tid(t: int) -> bool:
	return t == ArtThemeRes.TILE_ROAD or t == ArtThemeRes.TILE_PLAZA


func _is_path_tid(t: int) -> bool:
	return t == ArtThemeRes.TILE_ROAD or t == ArtThemeRes.TILE_PLAZA or t == ArtThemeRes.TILE_SOIL


## Pre-pass: decides per cell what each stacked overlay layer draws:
##  _nat_tid  natural layer (riverbank / sand / dirt, visual-only fillets, dirt underlay under cobbles)
##  _pav_tid  cobble layer (all paved cells as cobbles + rigid stairs / piers + fillets into neighbours)
##  _plz_tid  plaza slab layer (plaza cells + fillets into adjacent cobbles)
##  _base_tid ground under everything (grass, or sand / riverbank where paths run over them)
##  _cell_kind natural-layer shading kind (0 natural, 128 dirt, 192 dirt underlay)
func _compute_terrain_draw_plan() -> void:
	var total := _cols * _rows
	_nat_tid = PackedInt32Array(); _nat_tid.resize(total); _nat_tid.fill(-1)
	_pav_tid = PackedInt32Array(); _pav_tid.resize(total); _pav_tid.fill(-1)
	_plz_tid = PackedInt32Array(); _plz_tid.resize(total); _plz_tid.fill(-1)
	_base_tid = PackedInt32Array(); _base_tid.resize(total); _base_tid.fill(ArtThemeRes.TILE_GRASS)
	_cell_kind = PackedByteArray(); _cell_kind.resize(total); _cell_kind.fill(0)

	for y in range(_rows):
		for x in range(_cols):
			var idx := y * _cols + x
			var tid: int = _grid[idx]
			var bridged := _bridge_mask[idx] != 0

			var paved_nb := false
			var plaza_nb := false
			var soil_nb := false
			var natural_nb := -1
			var natural_ortho := false
			var cnt_grass := 0
			var cnt_sand := 0
			var cnt_bank := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var nx := x + dx
					var ny := y + dy
					if nx < 0 or nx >= _cols or ny < 0 or ny >= _rows:
						continue
					var nidx := ny * _cols + nx
					if _bridge_mask[nidx] != 0:
						continue
					var nt: int = _grid[nidx]
					var ortho := (dx == 0 or dy == 0)
					if _is_paved_tid(nt):
						paved_nb = true
						if nt == ArtThemeRes.TILE_PLAZA:
							plaza_nb = true
					elif nt == ArtThemeRes.TILE_SOIL:
						soil_nb = true
					elif nt == ArtThemeRes.TILE_SAND or nt == ArtThemeRes.TILE_RIVERBANK:
						if natural_nb == -1 or (ortho and not natural_ortho) or (nt == ArtThemeRes.TILE_SAND and natural_nb != ArtThemeRes.TILE_SAND):
							natural_nb = nt
							natural_ortho = natural_ortho or ortho
					if nt == ArtThemeRes.TILE_GRASS:
						cnt_grass += 1
					elif nt == ArtThemeRes.TILE_SAND:
						cnt_sand += 1
					elif nt == ArtThemeRes.TILE_RIVERBANK:
						cnt_bank += 1

			if tid == ArtThemeRes.TILE_WATER:
				_base_tid[idx] = -1
				if bridged:
					continue
				# Visual-only concave shoreline quad so inner water bends round off seamlessly
				if natural_nb != -1:
					_base_tid[idx] = ArtThemeRes.TILE_GRASS
					_nat_tid[idx] = natural_nb
				continue

			var rigid := tid == ArtThemeRes.TILE_STAIRS or tid == ArtThemeRes.TILE_PIER or tid == ArtThemeRes.TILE_CLIFF
			if rigid:
				_pav_tid[idx] = tid
				continue

			if _is_paved_tid(tid):
				_pav_tid[idx] = ArtThemeRes.TILE_ROAD
				if tid == ArtThemeRes.TILE_PLAZA:
					_plz_tid[idx] = ArtThemeRes.TILE_PLAZA
				elif plaza_nb:
					_plz_tid[idx] = ArtThemeRes.TILE_PLAZA # slab fillet bulging into the cobbles
				if soil_nb:
					_nat_tid[idx] = ArtThemeRes.TILE_SOIL
					_cell_kind[idx] = 192
				# Ground revealed outside the rounded outline = whatever the street runs over
				if cnt_sand > cnt_grass and cnt_sand >= cnt_bank:
					_base_tid[idx] = ArtThemeRes.TILE_SAND
				continue

			# Non-paved, non-water cell
			if tid == ArtThemeRes.TILE_SOIL:
				_nat_tid[idx] = ArtThemeRes.TILE_SOIL
				_cell_kind[idx] = 128
				if cnt_sand > 0:
					_base_tid[idx] = ArtThemeRes.TILE_SAND
			elif tid != ArtThemeRes.TILE_GRASS:
				_nat_tid[idx] = tid
			elif soil_nb:
				_nat_tid[idx] = ArtThemeRes.TILE_SOIL
				_cell_kind[idx] = 128
			elif natural_nb != -1:
				_nat_tid[idx] = natural_nb
			# Cobble fillet so curved street outlines can bulge into grass / dirt / sand neighbours
			if paved_nb:
				_pav_tid[idx] = ArtThemeRes.TILE_ROAD


func _make_edge_layer(layer_name: String, z: int, mode: int, ts: TileSet, masks: Dictionary) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = ts
	layer.z_index = z
	var mat := ShaderMaterial.new()
	mat.shader = OrganicEdgesShader
	mat.set_shader_parameter("blend_mask_tex", masks["blend"])
	mat.set_shader_parameter("paved_mask_tex", masks["paved"])
	mat.set_shader_parameter("cell_type_tex", masks["cell_type"])
	mat.set_shader_parameter("world_size", Vector2(_world_w, _world_h))
	mat.set_shader_parameter("layer_mode", mode)
	layer.material = mat
	add_child(layer)
	return layer


func _build_layered_tilemaps(cfg: Dictionary) -> void:
	_compute_terrain_draw_plan()
	var masks := _bake_organic_blend_and_foam_masks()
	var blend_mask_tex: ImageTexture = masks["blend"]
	var foam_mask_tex: ImageTexture = masks["foam"]

	# 1. Flowing Water Layer (z=-23, so swimming sea fish at z=-22 render over water and under piers/bridges!)
	_water_layer = TileMapLayer.new()
	_water_layer.name = "WaterTileMapLayer"
	_water_layer.tile_set = _theme.build_tileset(false)
	_water_layer.z_index = -23
	_water_layer.material = _create_flowing_water_material(Vector2(float(cfg.get("flow_dir_x", 0.042)), 0.005), foam_mask_tex)
	add_child(_water_layer)

	_swim_fish_system = CoastalSwimmingFishSystem2D.new()
	_swim_fish_system.name = "CoastalSwimmingFishSystem"
	add_child(_swim_fish_system)

	var water_col_body := StaticBody2D.new()
	water_col_body.name = "WaterCollisions"
	water_col_body.collision_layer = 1
	water_col_body.collision_mask = 0
	add_child(water_col_body)
	var cell_box := RectangleShape2D.new()
	cell_box.size = Vector2(TILE_SIZE, TILE_SIZE)

	# 2. Continuous Meadow Wash Base Layer (z=-21)
	_grass_base_layer = TileMapLayer.new()
	_grass_base_layer.name = "GrassBaseTileMapLayer"
	_grass_base_layer.tile_set = _water_layer.tile_set
	_grass_base_layer.z_index = -21
	var meadow_mat := ShaderMaterial.new()
	meadow_mat.shader = MeadowWashShader
	meadow_mat.set_shader_parameter("blend_mask_tex", blend_mask_tex)
	meadow_mat.set_shader_parameter("world_size", Vector2(_world_w, _world_h))
	_grass_base_layer.material = meadow_mat
	add_child(_grass_base_layer)

	# 3. Natural overlay (z=-20): curved riverbanks & beaches, soft grassy-edged dirt trails
	var solid_ts: TileSet = _theme.build_tileset(true)
	_terrain_layer = _make_edge_layer("TerrainTileMapLayer", -20, 0, solid_ts, masks)
	# 4. Cobble streets (z=-19): rounded curb-ringed outlines + crisp stairs / piers
	_paved_layer = _make_edge_layer("CobbleTileMapLayer", -19, 1, solid_ts, masks)
	# 5. Stone-slab plazas & building aprons inlaid in the cobbles (z=-18)
	_plaza_layer = _make_edge_layer("PlazaTileMapLayer", -18, 2, solid_ts, masks)

	# 6. Under-Bridge Water Drop Shadow (z=-17)
	var bridge_shadow := CurbAndBridgeShadowOverlay.new()
	bridge_shadow.name = "BridgeWaterShadow"
	bridge_shadow.cols = _cols
	bridge_shadow.rows = _rows
	bridge_shadow.grid = _grid
	bridge_shadow.bridge_mask = _bridge_mask
	bridge_shadow.mode = 0
	bridge_shadow.z_index = -17
	add_child(bridge_shadow)

	# 7. Elevated Wooden Bridge Deck Layer (z=-16)
	_bridge_layer = TileMapLayer.new()
	_bridge_layer.name = "BridgeTileMapLayer"
	_bridge_layer.tile_set = solid_ts
	_bridge_layer.z_index = -16
	add_child(_bridge_layer)

	for y in range(_rows):
		var row_off := y * _cols
		for x in range(_cols):
			var idx := row_off + x
			var tid: int = _grid[idx]
			var bridged := _bridge_mask[idx] != 0
			var cell := Vector2i(x, y)

			var touches_water := (tid == ArtThemeRes.TILE_WATER)
			if not touches_water:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var nx: int = x + dx
						var ny: int = y + dy
						if nx >= 0 and nx < _cols and ny >= 0 and ny < _rows and _grid[ny * _cols + nx] == ArtThemeRes.TILE_WATER:
							touches_water = true
			if touches_water:
				_water_layer.set_cell(cell, 0, ArtThemeRes.get_atlas_coords(ArtThemeRes.TILE_WATER, x, y))

			if tid == ArtThemeRes.TILE_WATER and not bridged:
				var cs := CollisionShape2D.new()
				cs.shape = cell_box
				cs.position = _cell_center(float(x), float(y))
				water_col_body.add_child(cs)

			if _base_tid[idx] != -1:
				_grass_base_layer.set_cell(cell, 0, ArtThemeRes.get_atlas_coords(_base_tid[idx], x, y, 0, 0, 0))
			if _nat_tid[idx] != -1:
				_terrain_layer.set_cell(cell, 0, ArtThemeRes.get_atlas_coords(_nat_tid[idx], x, y, 0, 0, 0))
			if _pav_tid[idx] != -1:
				_paved_layer.set_cell(cell, 0, ArtThemeRes.get_atlas_coords(_pav_tid[idx], x, y, int(_sub_x[idx]), int(_sub_y[idx]), 0))
			if _plz_tid[idx] != -1:
				_plaza_layer.set_cell(cell, 0, ArtThemeRes.get_atlas_coords(ArtThemeRes.TILE_PLAZA, x, y, 0, 0, 0))

			if bridged:
				_bridge_layer.set_cell(cell, 0, ArtThemeRes.get_atlas_coords(ArtThemeRes.TILE_PIER, x, y))


## Soft natural boundary colliders hidden inside the dense forested hills (replaces ugly 4-sided cliff box!)
func _build_perimeter_forest_colliders(cfg: Dictionary) -> void:
	var rects: Array = cfg.get("forest_bounds", [])
	if rects.is_empty():
		return
	var body := StaticBody2D.new()
	body.name = "ForestPerimeterBounds"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for r in rects:
		var rx := float(r[0]) * TILE_SIZE
		var ry := float(r[1]) * TILE_SIZE
		var rw := float(r[2]) * TILE_SIZE
		var rh := float(r[3]) * TILE_SIZE
		var cs := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(rw, rh)
		cs.shape = box
		cs.position = Vector2(rx + rw * 0.5, ry + rh * 0.5)
		body.add_child(cs)


func _create_flowing_water_material(flow_vel: Vector2, foam_mask_tex: ImageTexture) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WaterShader

	var water_tex := STM.load_tex(_theme.water_seamless_path)
	if water_tex != null:
		mat.set_shader_parameter("water_tex", water_tex)

	var fnl := FastNoiseLite.new()
	fnl.seed = 7719
	fnl.noise_type = FastNoiseLite.TYPE_PERLIN
	fnl.frequency = 0.024
	fnl.fractal_octaves = 2
	var ntex := NoiseTexture2D.new()
	ntex.width = 256
	ntex.height = 256
	ntex.seamless = true
	ntex.noise = fnl
	mat.set_shader_parameter("noise_tex", ntex)

	mat.set_shader_parameter("shore_mask_tex", foam_mask_tex)
	mat.set_shader_parameter("world_size", Vector2(_world_w, _world_h))
	mat.set_shader_parameter("flow_velocity", flow_vel)
	return mat


## Bakes 4x-resolution smoothed terrain masks:
##  blend RGBA: R = land over water (bridged cells count as land), G = overlay over grass,
##              B = rigid pier/stairs/cliff, A = path coverage (road/plaza/dirt, heavier blur = round corners)
##  paved R:    paved-only coverage (road/plaza) -> crisp rounded outline + curb ring
##  cell_type:  per-cell nearest lookup (0 natural / 128 dirt / 255 paved)
##  foam:       curved shoreline foam hugging the organic water contour
func _bake_organic_blend_and_foam_masks() -> Dictionary:
	var scale := 4
	var mw := _cols * scale
	var mh := _rows * scale
	var total := mw * mh

	var ch_r := PackedFloat32Array(); ch_r.resize(total)
	var ch_g := PackedFloat32Array(); ch_g.resize(total)
	var ch_b := PackedFloat32Array(); ch_b.resize(total)
	var ch_a := PackedFloat32Array(); ch_a.resize(total)
	var ch_p := PackedFloat32Array(); ch_p.resize(total)
	var ch_z := PackedFloat32Array(); ch_z.resize(total)

	for py in range(mh):
		var cy := clampi(py / scale, 0, _rows - 1)
		var row_off := py * mw
		for px in range(mw):
			var cx := clampi(px / scale, 0, _cols - 1)
			var cidx := cy * _cols + cx
			var tid: int = _grid[cidx]
			var bridged := _bridge_mask[cidx] != 0
			var is_rigid := (
				tid == ArtThemeRes.TILE_PIER
				or tid == ArtThemeRes.TILE_STAIRS
				or tid == ArtThemeRes.TILE_CLIFF
			)
			# Junction cells keep paths solid where they meet bridges, stairs and piers
			var junction := bridged or is_rigid
			# Path cells butting straight onto a bridge deck stay square (deck covers the seam)
			var bridgehead := false
			if _is_path_tid(tid):
				for off: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
					var bx := cx + off.x
					var by := cy + off.y
					if bx >= 0 and bx < _cols and by >= 0 and by < _rows and _bridge_mask[by * _cols + bx] != 0:
						bridgehead = true
			ch_r[row_off + px] = 0.0 if tid == ArtThemeRes.TILE_WATER else 1.0
			# Natural overlay coverage: paths count as lawn so banks / sand feather away where streets curve off
			ch_g[row_off + px] = 0.0 if (tid == ArtThemeRes.TILE_GRASS or _is_path_tid(tid)) else 1.0
			ch_b[row_off + px] = 1.0 if (is_rigid or bridgehead) else 0.0
			ch_a[row_off + px] = 1.0 if (_is_path_tid(tid) or junction) else 0.0
			ch_p[row_off + px] = 1.0 if (_is_paved_tid(tid) or junction) else 0.0
			ch_z[row_off + px] = 1.0 if (tid == ArtThemeRes.TILE_PLAZA or junction) else 0.0

	# Shore R gets 3 passes of rad=2; Grass G gets 2 passes of rad=2 (exact 4-subpixel = 1-tile support, zero quad-edge cutoff!)
	for _pass in range(3):
		ch_r = _blur_channel_2d(ch_r, mw, mh, 2)
	for _pass_g in range(2):
		ch_g = _blur_channel_2d(ch_g, mw, mh, 2)
	# Paths: wider kernel (sigma ~45px) so street corners sweep in generous natural arcs
	for _pass_a in range(2):
		ch_a = _blur_channel_2d(ch_a, mw, mh, 3)
		ch_p = _blur_channel_2d(ch_p, mw, mh, 3)
		ch_z = _blur_channel_2d(ch_z, mw, mh, 3)

	var blend_img := Image.create(mw, mh, false, Image.FORMAT_RGBA8)
	var foam_img := Image.create(mw, mh, false, Image.FORMAT_RGBA8)
	var paved_img := Image.create(mw, mh, false, Image.FORMAT_RGBA8)

	for i in range(total):
		var r := ch_r[i]
		blend_img.set_pixel(i % mw, i / mw, Color(r, ch_g[i], ch_b[i], ch_a[i]))
		paved_img.set_pixel(i % mw, i / mw, Color(ch_p[i], ch_z[i], 0.0, 1.0))
		# Smooth curved shoreline foam hugging the organic r=0.50 water contour!
		var foam_prox := clampf(1.0 - absf(r - 0.36) / 0.28, 0.0, 1.0)
		if r > 0.56:
			foam_prox = 0.0
		foam_img.set_pixel(i % mw, i / mw, Color(foam_prox, foam_prox, foam_prox, 1.0))

	var type_img := Image.create(_cols, _rows, false, Image.FORMAT_RGBA8)
	for cy2 in range(_rows):
		for cx2 in range(_cols):
			var k := float(_cell_kind[cy2 * _cols + cx2]) / 255.0
			type_img.set_pixel(cx2, cy2, Color(k, k, k, 1.0))

	return {
		"blend": ImageTexture.create_from_image(blend_img),
		"foam": ImageTexture.create_from_image(foam_img),
		"paved": ImageTexture.create_from_image(paved_img),
		"cell_type": ImageTexture.create_from_image(type_img)
	}


func _blur_channel_2d(src: PackedFloat32Array, w: int, h: int, rad: int) -> PackedFloat32Array:
	var tmp := PackedFloat32Array(); tmp.resize(w * h)
	var dst := PackedFloat32Array(); dst.resize(w * h)
	var inv := 1.0 / float(rad * 2 + 1)
	for y in range(h):
		var ro := y * w
		for x in range(w):
			var acc := 0.0
			for dx in range(-rad, rad + 1):
				acc += src[ro + clampi(x + dx, 0, w - 1)]
			tmp[ro + x] = acc * inv
	for y in range(h):
		var ro := y * w
		for x in range(w):
			var acc := 0.0
			for dy in range(-rad, rad + 1):
				acc += tmp[clampi(y + dy, 0, h - 1) * w + x]
			dst[ro + x] = acc * inv
	return dst


func _build_ground_details_layer(_cfg: Dictionary) -> void:
	_ground_details = Node2D.new()
	_ground_details.name = "GroundDetails"
	_ground_details.z_index = -15
	add_child(_ground_details)

	var tex_tuft := STM.load_tex(_theme.get_detail_sprite_path("grass_tuft"))
	var tex_flower := STM.load_tex(_theme.get_detail_sprite_path("wildflowers"))
	var tex_pebble := STM.load_tex(_theme.get_detail_sprite_path("pebbles"))
	var tex_clover := STM.load_tex(_theme.get_detail_sprite_path("clover"))
	if tex_tuft == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 90210 + zone_id.hash()

	for y in range(2, _rows - 2):
		for x in range(2, _cols - 2):
			var idx := y * _cols + x
			if _bridge_mask[idx] != 0 or _wall_mask[idx] != 0:
				continue
			var tid: int = _grid[idx]

			# 1. Soften all Plaza / Road curb edges & corners with organic tufts, wildflowers & pebbles
			if tid == ArtThemeRes.TILE_GRASS or tid == ArtThemeRes.TILE_SAND or tid == ArtThemeRes.TILE_RIVERBANK:
				var adj_paved := 0
				for off in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nt: int = _grid[(y + off.y) * _cols + (x + off.x)]
					if nt == ArtThemeRes.TILE_PLAZA or nt == ArtThemeRes.TILE_ROAD:
						adj_paved += 1
				var diag_paved := false
				for doff in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
					var dt: int = _grid[(y + doff.y) * _cols + (x + doff.x)]
					if dt == ArtThemeRes.TILE_PLAZA or dt == ArtThemeRes.TILE_ROAD:
						diag_paved = true
						break

				if adj_paved >= 2 or (adj_paved == 0 and diag_paved):
					var ctex := tex_flower if rng.randf() < 0.48 else (tex_tuft if rng.randf() < 0.72 else tex_pebble)
					_add_ground_decal(ctex, _cell_center(float(x), float(y)) + Vector2(rng.randf_range(-16, 16), rng.randf_range(-16, 16)), rng, 1.08)
				elif adj_paved == 1 and rng.randf() < 0.46:
					var etex := tex_tuft if rng.randf() < 0.50 else (tex_pebble if rng.randf() < 0.76 else tex_flower)
					_add_ground_decal(etex, _cell_center(float(x), float(y)) + Vector2(rng.randf_range(-18, 18), rng.randf_range(-18, 18)), rng)

			# 2. Riverbank & bay shore reeds, tufts & wet river pebbles
			if tid == ArtThemeRes.TILE_RIVERBANK and rng.randf() < 0.62:
				var rtex := tex_tuft if rng.randf() < 0.58 else (tex_pebble if rng.randf() < 0.86 else tex_clover)
				_add_ground_decal(rtex, _cell_center(float(x), float(y)) + Vector2(rng.randf_range(-22, 22), rng.randf_range(-20, 20)), rng, 1.15)

			# 3. Non-uniform scatter across open spot-free grass lawns
			elif tid == ArtThemeRes.TILE_GRASS and rng.randf() < 0.30:
				var roll := rng.randf()
				var gtex := tex_tuft
				if roll > 0.78:
					gtex = tex_flower
				elif roll > 0.50:
					gtex = tex_clover
				elif roll > 0.36:
					gtex = tex_pebble
				_add_ground_decal(gtex, _cell_center(float(x), float(y)) + Vector2(rng.randf_range(-26, 26), rng.randf_range(-26, 26)), rng)


func _add_ground_decal(tex: Texture2D, pos: Vector2, rng: RandomNumberGenerator, scale_boost: float = 1.0) -> void:
	if tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.position = pos
	var sc := rng.randf_range(0.74, 1.18) * scale_boost
	sp.scale = Vector2(sc, sc)
	sp.flip_h = rng.randf() < 0.5
	var warm := rng.randf_range(0.94, 1.05)
	sp.modulate = Color(warm, rng.randf_range(0.95, 1.04), rng.randf_range(0.93, 1.02), 0.94)
	_ground_details.add_child(sp)


func _build_ysort_world(cfg: Dictionary) -> void:
	_ysort = Node2D.new()
	_ysort.name = "YSortObjects"
	_ysort.y_sort_enabled = true
	add_child(_ysort)

	for b in cfg.get("buildings", []):
		_spawn_building_slot(b)

	for br in cfg.get("bridge_railings", []):
		_spawn_bridge_railings(br)

	var pidx := 0
	for pr in cfg.get("props", []):
		_spawn_prop(pr, pidx)
		pidx += 1

	var sm := get_node_or_null("/root/SceneManager")
	var stm := get_node_or_null("/root/SceneTransitionManager")
	var skey: String = str(sm.pending_spawn_key) if sm != null else "default"
	if zone_id == "Zone3_UptownCivic" and skey == "default":
		skey = "uptown"
	elif zone_id == "Zone4_SeawallBeach" and skey == "default":
		skey = "beach"
	if (zone_id == "Zone2_FishboneHarbor" or zone_id == "Zone4_SeawallBeach") and stm != null and bool(stm.spawn_at_pier_end):
		skey = "from_underwater"
		stm.spawn_at_pier_end = false

	var spawns: Dictionary = cfg.get("spawns", {})
	var scell: Array = spawns.get(skey, spawns.get("default", [34.5, 10.8]))
	var spawn_pos := _cell_center(float(scell[0]), float(scell[1]))

	_player = Player2D.new()
	_player.name = "Protagonist"
	_player.position = spawn_pos
	_player.collision_layer = 2
	_player.collision_mask = 1
	_player.world_bounds = Rect2(40.0, 40.0, _world_w - 80.0, _world_h - 64.0)
	_player.hud_ref = get_node_or_null("MinimalHUD") as MinimalHarborHUD
	_ysort.add_child(_player)

	var shiba := ShibaFollower2D.new()
	shiba.name = "ShibaCompanion"
	shiba.position = spawn_pos + Vector2(-34.0, 12.0)
	shiba.collision_layer = 4
	shiba.collision_mask = 1
	shiba.world_bounds = Rect2(40.0, 40.0, _world_w - 80.0, _world_h - 64.0)
	_ysort.add_child(shiba)
	shiba.set_target(_player)
	_player.shiba_ref = shiba

	if sm != null:
		sm.pending_spawn_key = "default"

	for npc_cfg in cfg.get("npcs", []):
		var npc := NPCScene.instantiate() as TownNPC
		var nid: String = str(npc_cfg["id"])
		var start_cell: Array = npc_cfg["cell"]
		npc.name = "NPC_" + nid
		npc.position = _cell_center(float(start_cell[0]), float(start_cell[1]))
		npc.target_height_px = float(npc_cfg.get("height", 96.0))
		npc.walk_speed = float(npc_cfg.get("speed", 58.0))

		var wps: Array = []
		for wc in npc_cfg.get("waypoints", []):
			wps.append(_cell_center(float(wc[0]), float(wc[1])))

		npc.setup(
			nid,
			str(npc_cfg["name"]),
			_theme.get_npc_sprite_path(nid),
			npc_cfg["lines"],
			wps,
			_theme.get_npc_walk_frame_paths(nid)
		)
		_ysort.add_child(npc)


## Spawns per-post Y-sorted 3D wooden railings PLUS solid side guardrail colliders!
func _spawn_bridge_railings(br: Dictionary) -> void:
	var x0 := int(br["x"])
	var y0 := int(br["y"])
	var w := int(br["w"])
	var h := int(br["h"])
	var vert := bool(br.get("vertical", true))

	if vert:
		for side in [-1, 1]:
			var rx := float(x0 * TILE_SIZE) + 6.0 if side < 0 else float((x0 + w) * TILE_SIZE) - 6.0
			# Solid physical guardrail along left & right edges of vertical bridge
			var guard := Node2D.new()
			guard.name = "BridgeGuardV_%d_%d_%d" % [x0, y0, side]
			guard.position = Vector2(rx, float(y0 * TILE_SIZE) + float(h * TILE_SIZE) * 0.5)
			_add_box_collider(guard, Vector2(14.0, float(h * TILE_SIZE)), Vector2.ZERO)
			add_child(guard)

			# Per-post Y-sorted posts & sagging ropes so characters never clip over bridge posts!
			for i in range(h + 1):
				var post := BridgePostSegment2D.new()
				post.name = "BridgePostV_%d_%d_%d_%d" % [x0, y0, side, i]
				post.position = Vector2(rx, float((y0 + i) * TILE_SIZE))
				if i > 0:
					post.has_rope_to_offset = true
					post.rope_delta = Vector2(0.0, -float(TILE_SIZE))
				_ysort.add_child(post)
	else:
		for side in [-1, 1]:
			var ry := float(y0 * TILE_SIZE) + 6.0 if side < 0 else float((y0 + h) * TILE_SIZE) - 6.0
			var guard := Node2D.new()
			guard.name = "BridgeGuardH_%d_%d_%d" % [x0, y0, side]
			guard.position = Vector2(float(x0 * TILE_SIZE) + float(w * TILE_SIZE) * 0.5, ry)
			_add_box_collider(guard, Vector2(float(w * TILE_SIZE), 14.0), Vector2.ZERO)
			add_child(guard)

			for i in range(w + 1):
				var post := BridgePostSegment2D.new()
				post.name = "BridgePostH_%d_%d_%d_%d" % [x0, y0, side, i]
				post.position = Vector2(float((x0 + i) * TILE_SIZE), ry)
				if i < w:
					post.has_rope_to_offset = true
					post.rope_delta = Vector2(float(TILE_SIZE), 0.0)
				_ysort.add_child(post)


func _spawn_building_slot(b: Dictionary) -> void:
	var key: String = str(b["key"])
	var gx: int = int(b["cell"][0])
	var gy: int = int(b["cell"][1])
	var fw: int = int(b["footprint"][0])
	var fh: int = int(b["footprint"][1])
	var label_txt: String = str(b.get("label", key))

	var foot_w := float(fw * TILE_SIZE)
	var foot_h := float(fh * TILE_SIZE)
	var anchor := Vector2((float(gx) + float(fw) * 0.5) * TILE_SIZE, float(gy + fh) * TILE_SIZE)
	_building_anchors[key] = anchor

	var slot := Node2D.new()
	slot.name = "Building_" + key
	slot.position = anchor
	_ysort.add_child(slot)

	# 1. Soft wide warm-grey Contact Shadow directly along building bottom seam
	var base_shadow := Sprite2D.new()
	base_shadow.name = "BaseContactShadow"
	base_shadow.texture = _make_warm_contact_shadow_tex()
	base_shadow.position = Vector2(0.0, 2.0)
	base_shadow.scale = Vector2((foot_w * 1.10) / 128.0, 38.0 / 64.0)
	base_shadow.z_index = -1
	slot.add_child(base_shadow)

	var deep_shadow := Sprite2D.new()
	deep_shadow.texture = _make_warm_contact_shadow_tex()
	deep_shadow.position = Vector2(0.0, -foot_h * 0.22)
	deep_shadow.scale = Vector2((foot_w * 1.04) / 128.0, (foot_h * 0.72) / 64.0)
	deep_shadow.modulate.a = 0.65
	deep_shadow.z_index = -2
	slot.add_child(deep_shadow)

	# 2. Flush Solid Footprint Collider: bottom edge reaches y=-2.0 so player CANNOT walk into front walls!
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	var col_h := foot_h * 0.78
	rect.size = Vector2(foot_w - 16.0, col_h)
	cs.shape = rect
	cs.position = Vector2(0.0, -col_h * 0.5 - 2.0)
	body.add_child(cs)
	slot.add_child(body)

	# 3. Hand-painted woodcut building sprite
	var tex_path: String = _theme.get_building_sprite_path(key)
	var tex: Texture2D = STM.load_tex(tex_path)
	var eaves_sign_y := -clampf(foot_h * 0.48, 110.0, 138.0)
	if tex != null:
		var sp := Sprite2D.new()
		sp.name = "BuildingSprite"
		sp.texture = tex
		sp.centered = true
		var target_w := foot_w * 1.06
		var sc := target_w / float(tex.get_width())
		sp.scale = Vector2(sc, sc)
		var rendered_h := float(tex.get_height()) * sc
		sp.position = Vector2(0.0, -rendered_h * 0.50 + 5.0)
		slot.add_child(sp)
		eaves_sign_y = -clampf(rendered_h * 0.45, 114.0, 142.0)

	# 3.5 Pure Zelda-style facades: NO floating name plaque or [E] badge at the door.
	#     (The place name is shown only after entering / in the inspect dialogue title.)
	if bool(b.get("compound", false)):
		return

	# 4. Foreground YSortObjects Clutter WITH Physical Colliders "biting" 40%~50% of bottom wall seam!
	var flank_x := foot_w * 0.34
	match key:
		"town_hall":
			_spawn_wall_skirt_prop("bush",         anchor + Vector2(-flank_x - 18, 8), 130.0, false)
			_spawn_wall_skirt_prop("planter",      anchor + Vector2(-flank_x * 0.56, 8), 94.0, false)
			_spawn_wall_skirt_prop("planter",      anchor + Vector2(flank_x * 0.54, 8), 94.0, true)
			_spawn_wall_skirt_prop("notice_board", anchor + Vector2(flank_x + 8, 12), 94.0, false)
			_spawn_wall_skirt_prop("bush",         anchor + Vector2(flank_x + 58, 6), 116.0, true)
		"clinic", "flower_shop":
			_spawn_wall_skirt_prop("bush",    anchor + Vector2(-flank_x, 7), 122.0, false)
			_spawn_wall_skirt_prop("planter", anchor + Vector2(flank_x * 0.76, 8), 92.0, false)
			_spawn_wall_skirt_prop("bush",    anchor + Vector2(flank_x + 28, 6), 110.0, true)
		"bank":
			_spawn_wall_skirt_prop("planter", anchor + Vector2(-flank_x * 0.78, 8), 92.0, false)
			_spawn_wall_skirt_prop("bush",    anchor + Vector2(-flank_x - 24, 6), 116.0, true)
			_spawn_wall_skirt_prop("planter", anchor + Vector2(flank_x * 0.78, 8), 92.0, true)
		"fish_market":
			# Sits right on wooden harbor wharf edge -> oak fish barrels on dockside!
			_spawn_wall_skirt_prop("barrels", anchor + Vector2(-flank_x * 0.85, 8), 96.0, false)
		"tavern_0star", "noodle_shop", "boatyard":
			_spawn_wall_skirt_prop("barrels", anchor + Vector2(-flank_x - 4, 9), 98.0, false)
			_spawn_wall_skirt_prop("bush",    anchor + Vector2(flank_x + 12, 7), 114.0, true)
		_:
			_spawn_wall_skirt_prop("bush",    anchor + Vector2(-flank_x, 7), 114.0, false)
			_spawn_wall_skirt_prop("barrels", anchor + Vector2(flank_x, 8), 94.0, true)


func _spawn_wall_skirt_prop(kind: String, world_pos: Vector2, target_w: float, flip: bool) -> void:
	var tex := STM.load_tex(_theme.get_prop_sprite_path(kind))
	if tex == null:
		return
	_skirt_seq += 1
	var node := Node2D.new()
	node.name = "Skirt_%d_%s" % [_skirt_seq, kind]
	node.position = world_pos
	_ysort.add_child(node)

	# Physical anti-clipping collider for solid foreground clutter!
	match kind:
		"planter":
			_add_box_collider(node, Vector2(target_w * 0.68, 20.0), Vector2(0.0, -8.0))
		"barrels":
			_add_box_collider(node, Vector2(target_w * 0.66, 24.0), Vector2(0.0, -10.0))
		"notice_board":
			_add_box_collider(node, Vector2(target_w * 0.62, 18.0), Vector2(0.0, -8.0))
		"bush":
			_add_box_collider(node, Vector2(target_w * 0.42, 14.0), Vector2(0.0, -6.0))

	var sh := Sprite2D.new()
	sh.texture = _make_warm_contact_shadow_tex()
	sh.scale = Vector2(target_w / 135.0, 0.36)
	sh.position = Vector2(0.0, -1.0)
	sh.z_index = -1
	node.add_child(sh)

	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = true
	sp.flip_h = flip
	var sc := target_w / float(tex.get_width())
	sp.scale = Vector2(sc, sc)
	sp.position = Vector2(0.0, -float(tex.get_height()) * sc * 0.48 + 3.0)
	node.add_child(sp)


func _spawn_prop(pr: Dictionary, pidx: int = 0) -> void:
	var kind: String = str(pr["kind"])
	var pos := _cell_center(float(pr["cell"][0]), float(pr["cell"][1]))

	if kind == "signpost":
		var wf := CoastalWayfinderPost2D.new()
		wf.name = "Prop_%d_signpost" % pidx
		wf.position = pos
		_ysort.add_child(wf)
		wf.setup(pr, _player, _make_warm_contact_shadow_tex())
		_wayfinder_posts.append(wf)
		return

	var node := Node2D.new()
	node.name = "Prop_%d_%s" % [pidx, kind]
	node.position = pos
	_ysort.add_child(node)

	var tex_path: String = _theme.get_prop_sprite_path(kind)
	var tex: Texture2D = STM.load_tex(tex_path)
	if tex == null:
		return

	# Special multi-part split for fishbone_arch:
	# Left & Right A-frame base pillars are Y-sorted on ground (z_index=0) with box colliders,
	# while ONLY the upper arched rib span + hanging lanterns render overhead (z_index=10)!
	if kind == "fishbone_arch":
		var arch_w := 340.0
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		var asc := arch_w / tw
		var split_ratio := 0.62
		var top_h_px := roundf(th * split_ratio)
		var bot_h_px := th - top_h_px
		var side_w_px := roundf(tw * 0.42)

		var left_leg := Sprite2D.new()
		left_leg.name = "ArchPillarLeft"
		left_leg.texture = tex
		left_leg.region_enabled = true
		left_leg.region_rect = Rect2(0.0, top_h_px, side_w_px, bot_h_px)
		left_leg.centered = true
		left_leg.scale = Vector2(asc, asc)
		left_leg.position = Vector2(-(tw * 0.5 - side_w_px * 0.5) * asc, -bot_h_px * asc * 0.5 + 4.0)
		node.add_child(left_leg)
		_add_box_collider(node, Vector2(52.0, 28.0), Vector2(-124.0, -10.0))

		var right_leg := Sprite2D.new()
		right_leg.name = "ArchPillarRight"
		right_leg.texture = tex
		right_leg.region_enabled = true
		right_leg.region_rect = Rect2(tw - side_w_px, top_h_px, side_w_px, bot_h_px)
		right_leg.centered = true
		right_leg.scale = Vector2(asc, asc)
		right_leg.position = Vector2((tw * 0.5 - side_w_px * 0.5) * asc, -bot_h_px * asc * 0.5 + 4.0)
		node.add_child(right_leg)
		_add_box_collider(node, Vector2(52.0, 28.0), Vector2(124.0, -10.0))

		var upper_span := Sprite2D.new()
		upper_span.name = "ArchOverheadSpan"
		upper_span.texture = tex
		upper_span.region_enabled = true
		upper_span.region_rect = Rect2(0.0, 0.0, tw, top_h_px)
		upper_span.centered = true
		upper_span.scale = Vector2(asc, asc)
		upper_span.position = Vector2(0.0, -(bot_h_px + top_h_px * 0.5) * asc + 4.0)
		upper_span.z_index = 10
		node.add_child(upper_span)
		return

	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = true
	sp.flip_h = bool(pr.get("flip", false))

	var target_w := float(pr.get("width", 160.0))
	match kind:
		"tree":
			target_w = float(pr.get("width", 224.0))
			_add_box_collider(node, Vector2(36, 20), Vector2(0, -8))
		"fountain":
			target_w = 228.0
			_add_box_collider(node, Vector2(168, 108), Vector2(0, -34))
		"boat":
			target_w = 272.0
			_add_box_collider(node, Vector2(212, 84), Vector2(0, -28))
		"lamp":
			target_w = 46.0
			_add_box_collider(node, Vector2(16, 12), Vector2(0, -4))
		"campfire":
			target_w = 126.0
			_add_box_collider(node, Vector2(68, 40), Vector2(0, -14))
		"bush":
			target_w = float(pr.get("width", 122.0))
			_add_box_collider(node, Vector2(target_w * 0.42, 14.0), Vector2(0, -6))
		"planter":
			target_w = float(pr.get("width", 94.0))
			_add_box_collider(node, Vector2(target_w * 0.68, 20.0), Vector2(0, -8))
		"notice_board":
			target_w = float(pr.get("width", 94.0))
			_add_box_collider(node, Vector2(target_w * 0.62, 18.0), Vector2(0, -8))
		"barrels":
			target_w = float(pr.get("width", 96.0))
			_add_box_collider(node, Vector2(target_w * 0.66, 24.0), Vector2(0, -10))
		"boulder":
			target_w = float(pr.get("width", 106.0))
			_add_box_collider(node, Vector2(64, 28), Vector2(0, -10))
		"cliff_vines":
			target_w = float(pr.get("width", 152.0))
		"bicycle":
			target_w = float(pr.get("width", 90.0))
			_add_box_collider(node, Vector2(target_w * 0.70, 14.0), Vector2(0, -6))
		"firewood":
			target_w = float(pr.get("width", 92.0))
			_add_box_collider(node, Vector2(target_w * 0.72, 22.0), Vector2(0, -9))
		"bench":
			target_w = float(pr.get("width", 84.0))
			_add_box_collider(node, Vector2(target_w * 0.72, 16.0), Vector2(0, -7))
		"pots":
			target_w = float(pr.get("width", 54.0))
			_add_box_collider(node, Vector2(target_w * 0.70, 14.0), Vector2(0, -6))
		"flowers":
			target_w = float(pr.get("width", 80.0))
		"ivy":
			target_w = float(pr.get("width", 74.0))

	var sc := target_w / float(tex.get_width())
	sp.scale = Vector2(sc, sc)
	if kind == "cliff_vines":
		sp.position = Vector2(0.0, float(tex.get_height()) * sc * 0.35)
	else:
		sp.position = Vector2(0.0, -float(tex.get_height()) * sc * 0.50 + 4.0)
	node.add_child(sp)

	if kind != "cliff_vines" and kind != "ivy":
		var sh := Sprite2D.new()
		sh.name = "RootContactShadow"
		sh.texture = _make_warm_contact_shadow_tex()
		var sh_w := (target_w * 0.68 if kind == "tree" else target_w * 0.82) / 128.0
		var sh_h := (0.58 if kind == "tree" else 0.42)
		sh.scale = Vector2(sh_w, sh_h)
		sh.position = Vector2(0.0, 2.0 if kind == "boat" else -3.0)
		sh.z_index = -1
		node.add_child(sh)

		if kind == "tree":
			var tuft_tex := STM.load_tex(_theme.get_detail_sprite_path("grass_tuft"))
			if tuft_tex != null:
				for side in [-1, 1]:
					var tf := Sprite2D.new()
					tf.texture = tuft_tex
					tf.flip_h = side > 0
					tf.scale = Vector2(0.88, 0.88)
					tf.position = Vector2(float(side) * 28.0, 5.0)
					node.add_child(tf)


static var _cached_warm_shadow: Texture2D = null

static func _make_warm_contact_shadow_tex() -> Texture2D:
	if _cached_warm_shadow != null:
		return _cached_warm_shadow
	var w := 128
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ny := (float(y) - float(h) * 0.5) / (float(h) * 0.5)
		for x in range(w):
			var nx := (float(x) - float(w) * 0.5) / (float(w) * 0.5)
			var d := sqrt(nx * nx + ny * ny)
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 1.75) * 0.44
			img.set_pixel(x, y, Color(0.15, 0.13, 0.11, a))
	_cached_warm_shadow = ImageTexture.create_from_image(img)
	return _cached_warm_shadow


func _add_box_collider(parent: Node2D, sz: Vector2, off: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = sz
	cs.shape = rect
	cs.position = off
	body.add_child(cs)
	parent.add_child(body)


func _build_camera() -> void:
	var cam := Camera2D.new()
	cam.name = "ZoneCamera"
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 14.0
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(_world_w)
	cam.limit_bottom = int(_world_h)
	_player.add_child(cam)
	cam.make_current()


func _build_exits(cfg: Dictionary) -> void:
	for ex in cfg.get("exits", []):
		var area := Area2D.new()
		area.name = "Exit_" + str(ex["target"])
		area.position = _cell_center(float(ex["cell"][0]), float(ex["cell"][1]))
		area.collision_layer = 8
		area.collision_mask = 2

		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(float(ex["size"][0]), float(ex["size"][1]))
		cs.shape = rect
		area.add_child(cs)

		var badge_off := Vector2(float(ex["badge_off"][0]), float(ex["badge_off"][1]))
		area.add_child(SM.make_exit_badge(str(ex["label"]), badge_off))

		var target_zone: String = str(ex["target"])
		var target_spawn: String = str(ex["spawn"])
		area.body_entered.connect(func(b: Node2D) -> void:
			if b == _player:
				var sm := get_node_or_null("/root/SceneManager")
				if sm != null and sm.can_trigger_exit():
					sm.go_to(target_zone, target_spawn)
		)
		add_child(area)


func _build_interact_spots(cfg: Dictionary) -> void:
	_spot_signboard = CoastalSignboard2D.new()
	_spot_signboard.name = "StandaloneSpotSignboard"
	_spot_signboard.z_index = 38
	_spot_signboard.setup("出海捕鱼", "fishing_spot", true, true)
	_spot_signboard.visible = false
	add_child(_spot_signboard)

	for sp in cfg.get("spots", []):
		var area := Area2D.new()
		area.name = "Spot_" + str(sp.get("building_key", sp["action"]))
		var world_pos := _cell_center(float(sp["cell"][0]), float(sp["cell"][1]))
		area.position = world_pos
		area.collision_layer = 8
		area.collision_mask = 2

		var cs := CollisionShape2D.new()
		var circ := CircleShape2D.new()
		circ.radius = float(sp.get("radius", 60.0))
		cs.shape = circ
		area.add_child(cs)

		var spot_data: Dictionary = sp.duplicate(true)
		area.body_entered.connect(func(b: Node2D) -> void:
			if b == _player:
				# Clear previous spot highlight if transitioning directly between adjacent spots
				var prev_bkey := str(_active_spot.get("building_key", ""))
				if not prev_bkey.is_empty() and _building_signs.has(prev_bkey):
					(_building_signs[prev_bkey] as CoastalSignboard2D).set_interact_active(false)

				_active_spot = spot_data
				var bkey := str(spot_data.get("building_key", ""))
				if not bkey.is_empty():
					# Building doors stay visually pure: interaction works, but no prompt is drawn.
					_spot_signboard.visible = false
				else:
					var ic_key := str(spot_data.get("icon", "boatyard" if str(spot_data.get("action", "")) == "dive_fishing" else "fishing_spot"))
					_spot_signboard.set_title_and_key(str(spot_data["label"]), "[E]", ic_key)
					_spot_signboard.set_interact_active(true, "[E]")
					_spot_signboard.position = world_pos + Vector2(0.0, -72.0)
					_spot_signboard.visible = true
		)
		area.body_exited.connect(func(b: Node2D) -> void:
			if b == _player:
				var bkey := str(spot_data.get("building_key", ""))
				if not bkey.is_empty() and _building_signs.has(bkey):
					(_building_signs[bkey] as CoastalSignboard2D).set_interact_active(false)
				if _active_spot == spot_data:
					_active_spot = {}
					_spot_signboard.visible = false
		)
		add_child(area)


func _build_lanterns(cfg: Dictionary) -> void:
	var glow_tex := _make_radial_glow_tex()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	for pt in cfg.get("lanterns", []):
		var sp := Sprite2D.new()
		sp.texture = glow_tex
		sp.material = mat
		sp.position = _cell_center(float(pt[0]), float(pt[1]))
		var s: float = float(pt[2]) if pt.size() >= 3 else 1.5
		sp.scale = Vector2(s, s)
		sp.modulate = _theme.lantern_color
		sp.z_index = 18
		add_child(sp)
		_glow_nodes.append(sp)


## Adds living coastal atmosphere: wispy chimney smoke from kitchens/fish market & gliding harbor seagulls!
func _build_living_atmosphere(cfg: Dictionary) -> void:
	var smoke_layer := Node2D.new()
	smoke_layer.name = "ChimneySmokeLayer"
	smoke_layer.z_index = 16
	add_child(smoke_layer)

	var puff_tex := _make_radial_glow_tex()
	var chimneys: Array = []
	if zone_id == "Zone2_FishboneHarbor" or zone_id == "Zone4_SeawallBeach":
		chimneys = [
			_cell_center(43.2, 16.2), # Anglerfish Fish Market smokehouse chimney
			_cell_center(27.5, 17.6), # Boatyard forge stove
			_cell_center(16.0, 22.1)  # Crescent Beach campfire smoke
		]
	else:
		chimneys = [
			_cell_center(20.8, 21.8), # Grandfather's Seafood Tavern chimney
			_cell_center(7.4, 22.6),  # Old Friend Noodle Shop kitchen chimney
			_cell_center(47.2, 22.8)  # Flower Shop warm greenhouse stove
		]

	for ci in range(chimneys.size()):
		var puffs: Array[Sprite2D] = []
		for _p in range(6):
			var sp := Sprite2D.new()
			sp.texture = puff_tex
			sp.modulate = Color(0.95, 0.93, 0.88, 0.0)
			smoke_layer.add_child(sp)
			puffs.append(sp)
		_smoke_emitters.append({
			"origin": chimneys[ci],
			"puffs": puffs,
			"seed": float(ci) * 0.37
		})

	_seagull_system = CoastalSeagullSystem2D.new()
	_seagull_system.name = "CoastalSeagullSystem"
	add_child(_seagull_system)
	var shiba_node := _ysort.get_node_or_null("ShibaCompanion") as Node2D if _ysort != null else null
	_seagull_system.setup(zone_id, _world_w, _world_h, _ysort, _player, shiba_node, _make_warm_contact_shadow_tex())

	if _swim_fish_system != null:
		var eff_zone := "Zone2_FishboneHarbor" if zone_id == "Zone4_SeawallBeach" else ("Zone1_OldMainStreet" if zone_id == "Zone3_UptownCivic" else zone_id)
		_swim_fish_system.setup(eff_zone, _cols, _rows, _grid, _player)


func _execute_spot_action(spot: Dictionary) -> void:
	var action: String = str(spot.get("action", ""))
	var sm := get_node_or_null("/root/SceneManager")
	var stm := get_node_or_null("/root/SceneTransitionManager")
	var dm := get_node_or_null("/root/DialogueManager")

	match action:
		"enter_tavern":
			if sm != null and sm.can_trigger_exit():
				sm.go_to("CottageInterior", "from_outside")
		"dive_fishing":
			if stm != null:
				stm.transition_to_underwater()
		"shore_fishing":
			if _player != null and _player.has_method("try_start_fishing"):
				if _spot_signboard != null:
					_spot_signboard.visible = false
				_player.try_start_fishing()
		"inspect":
			if dm != null:
				dm.start_dialogue(
					str(spot.get("title", "鱼骨湾风物")),
					STM.load_tex(_theme.get_npc_sprite_path(str(spot.get("portrait_id", "protagonist_young")))),
					spot.get("lines", ["一切井然有序。"]),
					1.0
				)


static var _cached_glow: Texture2D = null

static func _make_radial_glow_tex() -> Texture2D:
	if _cached_glow != null:
		return _cached_glow
	var sz := 96
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - half, float(y) - half).length() / half
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 2.2)
			img.set_pixel(x, y, Color(1.0, 0.85, 0.45, a))
	_cached_glow = ImageTexture.create_from_image(img)
	return _cached_glow


# ==============================================================================
# ORGANIC COASTAL PENINSULA & CRESCENT HARBOR REGION BUILDERS
# ==============================================================================
func _build_region_data(region_key: String) -> Dictionary:
	var W := ArtThemeRes.TILE_WATER
	var S := ArtThemeRes.TILE_SAND
	var G := ArtThemeRes.TILE_GRASS
	var R := ArtThemeRes.TILE_ROAD
	var P := ArtThemeRes.TILE_PIER
	var Z := ArtThemeRes.TILE_PLAZA
	var D := ArtThemeRes.TILE_SOIL

	if region_key == "Zone1_OldMainStreet":
		_init_grid(72, 48, G)

		# ------------------------------------------------------------------
		# HILLSIDE COMPOUND TOWN (依山院落组团): two terraced tiers. Every core building is set into
		# the foot of a stone terrace wall (roof overlapping the wall), with a lower planted step at the
		# back-left, short side stairs in a wall gap on its right leading to a winding hill trail, a
		# low curved fence round its front yard (open only at the door steps), a slab apron flowing
		# into the curved lane, and a stepping-stone dirt fork toward the side stairs.
		# Tiers:  ridge trail (y~3) | civic back wall (y~6) | civic compounds (ay=10) | civic lane (y~12.7)
		#         | bluff wall (y~14) | creek (y 18-20) + terrace trail (y~22) | lower back wall (y~23.2)
		#         | lower compounds (ay=28) | Old Harbor Street (y~31) + square | south pass & woods
		# ------------------------------------------------------------------
		var b_bank := {"key": "bank",         "cell": [10, 5],  "footprint": [6, 5], "label": "小镇银行典当行"}
		var b_hall := {"key": "town_hall",    "cell": [31, 4],  "footprint": [8, 6], "label": "鱼骨湾市政厅"}
		var b_clin := {"key": "clinic",       "cell": [47, 5],  "footprint": [6, 5], "label": "观海小诊所"}
		var b_nood := {"key": "noodle_shop",  "cell": [6, 23],  "footprint": [5, 5], "label": "老友面馆"}
		var b_tav := {"key": "tavern_0star",  "cell": [16, 22], "footprint": [6, 6], "label": "外祖父的海鲜老馆"}
		var b_riv := {"key": "rival_plot",    "cell": [26, 23], "footprint": [6, 5], "label": "街对面竞品围挡"}
		var b_flow := {"key": "flower_shop",  "cell": [46, 23], "footprint": [7, 5], "label": "海风花店"}

		# 1. ORGANIC CURVED EASTERN OCEAN BAY + crescent sandy cove
		for y in range(48):
			var shore_x := 61 + int(round(sin(float(y) * 0.19) * 2.2 + cos(float(y) * 0.09) * 1.2))
			_paint_rect(shore_x, y, 72 - shore_x, 1, W)
			if y >= 23 and y <= 39:
				var cove_w := 2 + int(round(sin(float(y - 23) / 16.0 * PI) * 1.6 + sin(float(y) * 1.37) * 0.6))
				_paint_rect(shore_x - cove_w, y, cove_w, 1, S)

		# 2. MEANDERING CREEK between the two tiers (kept to 3 rows so both banks stay walkable)
		_paint_ellipse(4.6, 18.6, 2.2, 1.9, W)
		_paint_path([
			[5.0, 19.0], [8.0, 19.3], [12.0, 19.6], [16.0, 19.5], [21.5, 19.5], [25.5, 19.2],
			[29.0, 19.6], [33.0, 19.5], [37.0, 19.5], [40.5, 19.2], [44.5, 19.65], [49.0, 19.5],
			[54.0, 19.5], [57.5, 19.7], [61.0, 20.4], [66.0, 21.2]
		], 1.45, W)
		for bx in [17, 33, 50]:
			_paint_rect(bx, 18, 4, 3, W)
			for xx in range(bx, bx + 4):
				if _grid[17 * _cols + xx] == W:
					_grid[17 * _cols + xx] = G
				if _grid[21 * _cols + xx] == W:
					_grid[21 * _cols + xx] = G
		_auto_rim_riverbanks()

		# 3. Hill ridge trail behind the civic tier (dirt, disappears into the north woods)
		_paint_path([
			[4.5, 3.6], [9.0, 3.0], [13.0, 3.4], [17.4, 3.0], [22.0, 2.8], [27.0, 3.3], [32.0, 2.9],
			[36.5, 2.7], [40.5, 3.1], [45.0, 2.8], [50.0, 3.2], [54.5, 2.9], [58.5, 3.7]
		], 0.95, D)

		# 4. Civic lane (cobbles) winding in front of the civic yards + town hall slab forecourt
		var civic_lane: Array = [
			[5.5, 12.6], [10.0, 12.85], [13.0, 12.7], [16.0, 12.5], [19.0, 12.75], [23.0, 12.9],
			[27.0, 12.6], [31.0, 12.7], [35.0, 12.8], [39.0, 12.6], [43.0, 12.85], [47.0, 12.7],
			[50.0, 12.6], [53.0, 12.8], [56.0, 12.4], [58.6, 11.6]
		]
		_paint_path(civic_lane, 0.95, R)
		_paint_ellipse(35.0, 12.75, 4.4, 1.2, Z)
		for scx in [19.0, 35.0, 52.0]:
			_paint_ellipse(scx, 13.45, 2.4, 0.8, R) # bluff stair heads
		_paint_ellipse(59.6, 10.6, 1.7, 1.25, D)     # sea lookout

		# 5. Creek-side terrace trail + bridge landings and approaches
		_paint_path([
			[5.5, 22.3], [9.0, 22.1], [12.1, 22.4], [16.0, 22.2], [19.0, 21.9], [23.1, 22.3], [27.0, 22.1],
			[31.0, 22.0], [35.0, 21.9], [39.0, 22.1], [43.0, 22.3], [47.0, 22.0], [51.5, 21.9], [54.1, 22.4], [56.8, 22.9]
		], 0.9, D)
		for bx2 in [17, 33, 50]:
			var cx2 := float(bx2) + 2.0
			_paint_path([[cx2, 16.9], [cx2, 17.6]], 2.0, R)
			_paint_ellipse(cx2, 21.45, 2.35, 0.95, R)
		_paint_path([[35.0, 21.5], [35.0, 22.9]], 2.0, R)                    # to lower central stairs
		_paint_path([[35.0, 26.0], [35.6, 27.4], [36.6, 28.6]], 2.0, R)      # lower stairs -> square

		# 6. Old Harbor Street (cobbles), round fountain square, east street
		var street_w: Array = [[5.5, 31.2], [9.0, 30.9], [13.0, 30.8], [17.0, 30.9], [21.0, 31.1], [25.0, 31.0], [29.0, 30.9], [33.5, 31.0]]
		var street_e: Array = [[43.5, 31.0], [48.0, 30.9], [52.0, 31.0], [55.2, 31.4]]
		_paint_path(street_w, 1.25, R)
		_paint_path(street_e, 1.25, R)
		_paint_ellipse(38.5, 31.8, 5.8, 3.6, Z)
		_paint_path([[55.2, 31.4], [56.8, 32.0], [58.6, 32.4]], 1.0, D)
		_paint_path([[57.2, 32.1], [58.8, 32.4]], 1.0, S)

		# 7. Winding south pass to the harbor + dusty fork to the cove
		_paint_path([[38.3, 35.0], [37.6, 37.4], [35.6, 39.8], [34.0, 42.2], [34.0, 45.4]], 1.6, R)
		_paint_path([[36.8, 38.4], [40.5, 38.9], [44.5, 37.9], [48.5, 37.0], [52.5, 36.5], [56.0, 36.2], [58.3, 36.0]], 1.05, D)
		_paint_path([[56.6, 36.2], [58.5, 36.0]], 1.05, S)
		_paint_rect(32, 45, 4, 3, P) # Timber boardwalk overlook descending into Zone 2!

		# 8. Terrace walls (top-edge splines). Gaps = stairs.
		var zone1_walls: Array = [
			# Civic back wall (the hill behind bank / town hall / clinic); gaps at their side stairs
			{"pts": [[4.3, 6.6], [7.0, 6.3], [11.0, 6.0], [14.5, 6.1], [15.6, 6.0], [16.2, 6.0]], "height": 128.0, "taper_start": true, "taper_len": 1.8},
			{"pts": [[18.0, 6.0], [18.6, 6.0], [21.0, 6.35], [25.0, 6.6], [28.5, 6.3], [32.0, 6.0], [35.5, 5.8], [38.4, 5.95], [39.2, 6.0]], "height": 128.0},
			{"pts": [[41.0, 6.0], [41.6, 6.0], [44.0, 6.45], [47.0, 6.2], [50.5, 6.0], [52.6, 6.0], [53.2, 6.0]], "height": 128.0},
			{"pts": [[55.0, 6.0], [55.6, 6.0], [57.4, 6.5], [59.6, 7.4]], "height": 128.0, "taper_end": true, "taper_len": 1.8},
			# Bluff wall below the civic lane (tile stairs at x=17,33,50)
			{"pts": [[4.4, 13.5], [8.0, 14.2], [12.0, 14.55], [15.5, 14.25], [16.4, 14.0], [17.0, 14.0]], "height": 128.0, "taper_start": true, "taper_len": 2.0},
			{"pts": [[21.0, 14.0], [21.7, 14.0], [24.0, 14.4], [27.5, 14.6], [31.0, 14.3], [32.4, 14.0], [33.0, 14.0]], "height": 128.0},
			{"pts": [[37.0, 14.0], [37.6, 14.0], [40.0, 14.45], [44.0, 14.6], [48.0, 14.3], [49.4, 14.0], [50.0, 14.0]], "height": 128.0},
			{"pts": [[54.0, 14.0], [54.7, 14.0], [56.6, 14.45], [59.0, 15.3], [61.4, 16.4]], "height": 128.0, "taper_end": true, "taper_len": 2.0},
			# Lower back wall: the creek terrace the lower compounds are set into
			{"pts": [[4.2, 23.6], [7.0, 23.45], [9.6, 23.3], [10.7, 23.2], [11.2, 23.2]], "height": 128.0, "taper_start": true, "taper_len": 1.5},
			{"pts": [[13.0, 23.2], [13.6, 23.2], [16.0, 23.45], [19.0, 23.55], [21.6, 23.25], [22.2, 23.2]], "height": 128.0},
			{"pts": [[24.0, 23.2], [24.6, 23.2], [27.0, 23.45], [30.0, 23.35], [32.4, 23.0], [33.0, 23.0]], "height": 128.0},
			{"pts": [[37.0, 23.0], [37.6, 23.0], [41.0, 23.5], [45.0, 23.6], [49.5, 23.4], [52.6, 23.2], [53.2, 23.2]], "height": 128.0},
			{"pts": [[55.0, 23.2], [55.6, 23.2], [56.6, 23.55], [57.6, 24.2]], "height": 128.0, "taper_end": true, "taper_len": 1.6},
			# Low garden wall below Old Harbor Street
			{"pts": [[4.8, 34.0], [8.5, 34.4], [12.5, 34.1], [16.5, 34.5], [20.5, 34.2], [24.8, 33.6]], "height": 70.0, "taper_start": true, "taper_end": true, "taper_len": 2.4},
			# Mossy rock outcrops in the north woods (decor only)
			{"pts": [[8.0, 0.5], [12.0, 1.0], [16.0, 0.9], [20.0, 0.4]], "height": 92.0, "taper_start": true, "taper_end": true, "taper_len": 2.0, "solid": false},
			{"pts": [[43.0, 0.5], [47.0, 1.05], [51.0, 0.95], [56.0, 0.45]], "height": 92.0, "taper_start": true, "taper_end": true, "taper_len": 2.0, "solid": false}
		]
		var zone1_fences: Array = []
		var zone1_stones: Array = []
		var zone1_stairs: Array = []
		var props_list: Array = []
		var ctx := {"walls": zone1_walls, "props": props_list, "fences": zone1_fences, "stones": zone1_stones, "stairs": zone1_stairs}

		# 9. Compounds (paint aprons / forks / hill trails, add fences, stairs, step walls & clutter)
		_hillside_compound(b_bank, {"lane_pts": civic_lane, "lane_r": 0.95, "stair_x": 16.2, "stair_top": 6.0,
			"fork_pts": [[17.45, 11.8], [17.85, 10.5], [17.3, 9.1], [17.1, 8.2]],
			"hill_pts": [[17.1, 5.9], [17.35, 4.7], [17.5, 3.3]]}, ctx)
		_hillside_compound(b_hall, {"lane_pts": civic_lane, "lane_r": 0.95, "stair_x": 39.2, "stair_top": 6.0,
			"fork_pts": [[40.45, 11.9], [40.85, 10.5], [40.3, 9.1], [40.1, 8.2]],
			"hill_pts": [[40.1, 5.9], [40.3, 4.6], [40.5, 3.2]]}, ctx)
		_hillside_compound(b_clin, {"lane_pts": civic_lane, "lane_r": 0.95, "stair_x": 53.2, "stair_top": 6.0,
			"fork_pts": [[54.45, 11.8], [54.85, 10.4], [54.3, 9.0], [54.1, 8.2]],
			"hill_pts": [[54.1, 5.9], [54.3, 4.5], [54.5, 3.0]]}, ctx)
		_hillside_compound(b_nood, {"lane_pts": street_w, "lane_r": 1.25, "stair_x": 11.2, "stair_top": 23.2,
			"fork_pts": [[12.7, 29.8], [12.95, 28.5], [12.35, 26.9], [12.1, 25.4]]}, ctx)
		_hillside_compound(b_tav, {"lane_pts": street_w, "lane_r": 1.25, "stair_x": 22.2, "stair_top": 23.2,
			"fork_pts": [[23.85, 29.8], [23.95, 28.3], [23.5, 26.6], [23.1, 25.4]]}, ctx)
		_hillside_compound(b_riv, {"lane_pts": street_w, "lane_r": 1.25}, ctx)
		_hillside_compound(b_flow, {"lane_pts": street_e, "lane_r": 1.25, "stair_x": 53.2, "stair_top": 23.2,
			"fork_pts": [[54.45, 29.9], [54.85, 28.4], [54.4, 26.8], [54.1, 25.4]]}, ctx)

		# 10. Carved tile stairs through the bluff wall and the lower central wall
		_paint_stone_stairs(17, 14)
		_paint_stone_stairs(33, 14)
		_paint_stone_stairs(50, 14)
		_paint_stone_stairs(33, 23)

		# 11. Elevated 3D wooden bridges over the creek
		_paint_bridge_rect(17, 18, 4, 3)
		_paint_bridge_rect(33, 18, 4, 3)
		_paint_bridge_rect(50, 18, 4, 3)

		props_list.append_array([
			{"kind": "fountain", "cell": [38.0, 31.3]},
			{
				"kind": "signpost",
				"variant": "crossroad",
				"cell": [32.6, 34.8],
				"lines": [
					"↑ 市政厅/观海诊所",
					"← 海鲜老馆",
					"↓ 鱼骨港"
				]
			},
			{
				"kind": "signpost",
				"variant": "crossroad",
				"cell": [31.6, 16.5],
				"lines": [
					"↑ 鱼骨湾市政厅",
					"← 钱庄/东诊所",
					"↓ 中心广场"
				]
			},
			{
				"kind": "signpost",
				"variant": "coastal",
				"cell": [31.6, 42.4],
				"lines": [
					"↓ 月牙沙滩",
					"鱼骨码头"
				]
			},
			# Bridgehead lamps & barrels
			{"kind": "lamp",    "cell": [32.3, 17.3]},
			{"kind": "barrels", "cell": [37.6, 17.2], "width": 88.0},
			{"kind": "lamp",    "cell": [32.4, 21.6]},
			{"kind": "lamp",    "cell": [16.3, 17.3]},
			{"kind": "barrels", "cell": [21.6, 17.2], "width": 86.0},
			{"kind": "lamp",    "cell": [49.3, 17.3]},
			# Lamps along the south side of the streets / lane (never inside the yards)
			{"kind": "lamp", "cell": [9.5, 32.2]},
			{"kind": "lamp", "cell": [19.5, 32.4]},
			{"kind": "lamp", "cell": [28.0, 32.3]},
			{"kind": "lamp", "cell": [48.0, 32.3]},
			{"kind": "lamp", "cell": [32.7, 28.6]},
			{"kind": "lamp", "cell": [43.8, 28.6]},
			{"kind": "lamp", "cell": [10.5, 13.6]},
			{"kind": "lamp", "cell": [26.0, 13.8]},
			{"kind": "lamp", "cell": [44.0, 13.8]},
			{"kind": "lamp", "cell": [57.6, 10.0]},
			{"kind": "lamp", "cell": [32.4, 39.6]},
			# Bushes & boulders hiding wall ends and softening bends
			{"kind": "bush",    "cell": [3.9, 12.9], "width": 116.0},
			{"kind": "bush",    "cell": [44.4, 34.6], "width": 112.0, "flip": true},
			{"kind": "bush",    "cell": [24.8, 33.2], "width": 104.0},
			{"kind": "bush",    "cell": [4.2, 33.2], "width": 104.0},
			{"kind": "boulder", "cell": [3.7, 22.9], "width": 92.0},
			{"kind": "boulder", "cell": [57.4, 24.6], "width": 90.0, "flip": true},
			{"kind": "boulder", "cell": [60.9, 16.4], "width": 100.0},
			{"kind": "boulder", "cell": [58.9, 7.4], "width": 90.0},
			{"kind": "flowers", "cell": [37.8, 15.9], "width": 80.0},
			{"kind": "flowers", "cell": [15.3, 16.0], "width": 78.0, "flip": true},
			# Hill-top pines & wildflowers on the upper terraces (behind the compounds)
			{"kind": "tree", "cell": [5.5, 4.6]},  {"kind": "tree", "cell": [12.5, 4.4], "width": 210.0},
			{"kind": "tree", "cell": [21.5, 4.6]}, {"kind": "tree", "cell": [27.5, 4.8], "width": 200.0},
			{"kind": "tree", "cell": [44.5, 4.6]}, {"kind": "tree", "cell": [57.5, 4.7], "width": 206.0},
			{"kind": "flowers", "cell": [24.0, 5.2], "width": 76.0}, {"kind": "flowers", "cell": [47.5, 5.0], "width": 72.0, "flip": true},
			{"kind": "flowers", "cell": [9.0, 21.2], "width": 70.0}, {"kind": "flowers", "cell": [43.0, 21.2], "width": 70.0, "flip": true},
			# South woods
			{"kind": "tree", "cell": [2.8, 26.0]},  {"kind": "tree", "cell": [3.5, 37.0]},
			{"kind": "tree", "cell": [8.0, 38.5]},  {"kind": "tree", "cell": [12.5, 41.0]},
			{"kind": "tree", "cell": [17.5, 38.0]}, {"kind": "tree", "cell": [23.5, 40.0]},
			{"kind": "tree", "cell": [28.0, 43.4]}, {"kind": "tree", "cell": [20.5, 44.0]},
			{"kind": "tree", "cell": [12.0, 44.8]}, {"kind": "tree", "cell": [4.5, 43.5]},
			{"kind": "tree", "cell": [41.5, 41.2]}, {"kind": "tree", "cell": [46.5, 40.4]},
			{"kind": "tree", "cell": [53.0, 39.6]}, {"kind": "tree", "cell": [44.0, 44.3]},
			{"kind": "tree", "cell": [51.0, 44.4]}, {"kind": "tree", "cell": [56.5, 42.5]},
			{"kind": "tree", "cell": [28.6, 37.4]}, {"kind": "tree", "cell": [48.5, 34.4]}
		])

		# Ivy draping the terrace walls (follows each wall's top spline)
		var vine_slots: Array = [
			[0, 8.0], [0, 13.0], [1, 23.0], [1, 28.0], [2, 45.5], [3, 57.0],
			[4, 8.0], [4, 13.0], [5, 25.0], [5, 29.5], [6, 41.0], [6, 46.0], [7, 57.5],
			[9, 14.5], [10, 28.0], [11, 40.0], [11, 49.0], [13, 10.5], [13, 18.5]
		]
		for vs in vine_slots:
			var wv: Dictionary = zone1_walls[int(vs[0])]
			var vx := float(vs[1])
			var vy := _wall_top_y_at(wv, vx)
			props_list.append({"kind": "cliff_vines", "cell": [vx - 0.5, vy - 0.3], "width": 132.0 if float(wv.get("height", 128.0)) < 100.0 else 146.0, "flip": int(vx) % 2 == 0})


		return {
			"title": "鱼骨湾主镇 · 观海半岛",
			"walls": zone1_walls,
			"fences": zone1_fences,
			"stepping_stones": zone1_stones,
			"short_stairs": zone1_stairs,
			"flow_dir_x": 0.042,
			"forest_bounds": [
				[0, 0, 72, 2],    # North forest ridge
				[0, 2, 4, 46],    # West forest hills
				[5, 45, 26, 3],   # SW coastal woods (leaves x=31..36 South Harbor Pass open!)
				[37, 45, 26, 3]   # SE coastal bluff
			],
			"spawns": {
				"default": [34.5, 11.3],
				"from_interior": [18.5, 29.4],
				"from_harbor": [33.5, 43.2],
				"uptown": [34.5, 11.3],
				"from_uptown": [34.5, 11.3],
				"from_beach": [33.5, 43.2]
			},
			"bridge_railings": [
				{"x": 17, "y": 18, "w": 4, "h": 3, "vertical": true},
				{"x": 33, "y": 18, "w": 4, "h": 3, "vertical": true},
				{"x": 50, "y": 18, "w": 4, "h": 3, "vertical": true}
			],
			"buildings": [b_nood, b_tav, b_riv, b_flow, b_bank, b_hall, b_clin],
			"props": props_list,
			"lanterns": [
				[18.5, 28.8, 1.7], [8.0, 28.8, 1.4], [38.0, 31.3, 1.5],
				[34.5, 11.0, 1.6], [32.3, 17.5, 1.4], [12.5, 10.8, 1.3],
				[49.5, 10.8, 1.4], [49.0, 28.8, 1.4], [33.5, 42.0, 1.4]
			],
			"npcs": [
				{
					"id": "programmer",
					"name": "被裁程序员 · 阿码",
					"cell": [20.5, 30.5],
					"waypoints": [[15.5, 30.5], [26.0, 30.5], [32.0, 30.8], [20.5, 30.5]],
					"speed": 62.0,
					"lines": [
						"老板你好！我上周刚从大厂毕业……呃，是被裁了。",
						"你看街对面那块木围挡空地了吗？听说等你拿到一星，连锁巨头就要在那儿盖海鲜广场跟你打擂台！",
						"招我进店吧！洗盘子端菜、写防漏单扫码系统、给渔船装声呐雷达我全包了！"
					]
				},
				{
					"id": "noodle_boss",
					"name": "老友面馆 · 陈叔",
					"cell": [9.0, 30.4],
					"waypoints": [[7.5, 30.4], [14.5, 30.4], [14.5, 31.0], [8.0, 31.0]],
					"speed": 48.0,
					"lines": [
						"哼，你外祖父当年倔得像头礁石牛，临走还留着那本泛黄的旧菜谱吧？",
						"出海累了随时来隔壁喝碗热虾面；顺着广场南道穿松林下去就是月牙沙滩和灯笼鱼骨码头。"
					]
				},
				{
					"id": "florist",
					"name": "海风花店 · 小茉",
					"cell": [48.5, 30.6],
					"waypoints": [[52.5, 30.6], [45.5, 30.6], [42.5, 33.0], [48.5, 30.6]],
					"speed": 52.0,
					"lines": [
						"早呀！花店东边就是山泉入海的小沙湾，海风吹过来带着甜甜的花香呢！"
					]
				},
				{
					"id": "michelin_critic",
					"name": "退役评委 · 毒舌老严",
					"cell": [28.0, 12.5],
					"waypoints": [[28.0, 12.5], [23.5, 12.6], [30.0, 12.5], [34.5, 12.4], [34.5, 17.0], [34.5, 22.0], [34.5, 26.4], [36.5, 29.0], [34.5, 26.4], [34.5, 22.0], [34.5, 17.0], [34.5, 12.4]],
					"speed": 52.0,
					"lines": [
						"嗯？你就是海鲜老馆的新掌柜？记住：米其林三星看重野生稀有食材、火候、零差评与格调。",
						"我每天都会从市政厅走石阶、过木桥巡视老街，别让我看到你拿普通冰鲜糊弄食客。"
					]
				},
				{
					"id": "doctor",
					"name": "观海诊所 · 林医生",
					"cell": [47.0, 12.4],
					"waypoints": [[47.0, 12.4], [52.5, 12.4], [55.2, 12.0], [44.5, 12.5], [47.0, 12.4]],
					"speed": 48.0,
					"lines": [
						"诊所建在东崖观海台边，推开窗就能望见整片蔚蓝海湾与入海口，最适合静养。",
						"年轻时出海拼命没关系，上了年纪记得常上石阶来体检、备点腰椎膏药！"
					]
				}
			],
			"exits": [
				{
					"target": "Zone2_FishboneHarbor",
					"spawn": "from_town",
					"cell": [33.5, 47.0],
					"size": [240, 42],
					"label": "↓ 前往：月牙沙滩 & 灯笼鱼骨水产码头",
					"badge_off": [-132, -52]
				}
			],
			"spots": [
				{
					"action": "enter_tavern",
					"building_key": "tavern_0star",
					"label": "外祖父的海鲜老馆",
					"cell": [18.5, 28.5],
					"radius": 66.0
				},
				{
					"action": "inspect",
					"building_key": "noodle_shop",
					"label": "老友面馆",
					"title": "老友面馆",
					"portrait_id": "noodle_boss",
					"cell": [8.0, 28.5],
					"radius": 62.0,
					"lines": [
						"灶上熬着鲜甜浓白的海虾鱼骨高汤，老街坊们清晨出海前总爱来喝上一大碗。"
					]
				},
				{
					"action": "inspect",
					"building_key": "rival_plot",
					"label": "街对面竞品围挡",
					"title": "街对面围挡空地（未来竞品）",
					"portrait_id": "programmer",
					"cell": [28.5, 28.6],
					"radius": 64.0,
					"lines": [
						"就在外祖父海鲜老馆正街对面！木围挡里堆着红砖与脚手架，贴着“连锁海鲜广场筹建中”的告示。",
						"等老馆拿到【米其林一星】后，这里将拔地而起成为你最直接的街对面竞争对手！"
					]
				},
				{
					"action": "inspect",
					"building_key": "flower_shop",
					"label": "海风花店",
					"title": "海风花店与观海温室",
					"portrait_id": "florist",
					"cell": [49.0, 28.5],
					"radius": 64.0,
					"lines": [
						"木花架上摆满了耐海风的珊瑚雏菊与迷迭香盆栽，可为老馆餐桌添置提升格调的鲜花。"
					]
				},
				{
					"action": "inspect",
					"building_key": "bank",
					"label": "小镇银行典当行",
					"title": "鱼骨湾银行与典当行",
					"portrait_id": "protagonist_young",
					"cell": [12.5, 10.5],
					"radius": 62.0,
					"lines": [
						"可办理应急过桥贷款、典当旧物，或花小额手续费查投资客的征信底细！"
					]
				},
				{
					"action": "inspect",
					"building_key": "town_hall",
					"label": "鱼骨湾市政厅",
					"title": "鱼骨湾市政厅 · 公告栏",
					"portrait_id": "michelin_critic",
					"cell": [34.5, 10.5],
					"radius": 68.0,
					"lines": [
						"【节庆预告】夏季海鲜厨王争霸赛将于南岸月牙沙滩节庆亭隆重举办！",
						"【环保绿星】保持海湾清洁可获得镇政府补贴与米其林环保绿星提名。"
					]
				},
				{
					"action": "inspect",
					"building_key": "clinic",
					"label": "观海小诊所",
					"title": "观海小诊所",
					"portrait_id": "doctor",
					"cell": [49.5, 10.5],
					"radius": 62.0,
					"lines": [
						"飘着淡淡海草药香的临崖小诊所，备有深海潜捕防寒汤剂与跌打膏药。"
					]
				}
			]
		}

	# --------------------------------------------------------------------------
	# REGION 2: 南岸月牙沙滩与灯笼鱼骨水产码头 (68x46 tiles = 4352x2944 px)
	# True Waterfront Logic: Boatyard & Anglerfish Skull Fish Market stand directly
	# on timber harbor piers surrounded by open flowing seawater & moored trawlers!
	# --------------------------------------------------------------------------
	_init_grid(68, 46, W)

	# 1. Curved North Coastal Forest Bluff (open sea on far east x>=53!) — land runs under the wall faces
	for x in range(2, 50):
		var bluff_h := 12 if (x >= 26) else 11
		_paint_rect(x, 1, 1, bluff_h, G)
	_paint_rect(55, 6, 10, 11, G) # East headland (incl. ground under its wall)

	# 2. WEST WING: Natural Crescent Golden Sandy Beach (x=4..25)
	for x in range(4, 26):
		var bay_curve := int(round(sin(float(x - 4) * 0.22) * 3.2))
		var shore_y := 26 + bay_curve
		_paint_rect(x, 11, 1, shore_y - 11, S)
	# Rustic West Beach Fishing Pier jutting out from Crescent Beach into the surf
	_paint_rect(11, 27, 3, 10, P)

	# 3. CENTRAL-EAST HARBOR: sandy quay approach + Waterfront Timber Wharf Peninsula!
	_paint_rect(26, 12, 12, 6, S)
	# Timber Harbor Wharf Deck sitting DIRECTLY over open seawater (x=25..47, y=18..24)!
	_paint_rect(25, 18, 23, 7, P)
	# Carve a realistic boat-launch water slipway notch between Boatyard and Central Pier (x=25..29, y=24)
	_paint_rect(25, 24, 4, 1, W)
	# Central Shore-Fishing Long Pier (x=31..34, y=25..38)
	_paint_rect(31, 25, 4, 14, P)
	# Deep-Water Trawler & Anglerfish Market Pier (x=41..45, y=25..40)
	_paint_rect(41, 25, 5, 16, P)

	# 4. EAST ROCKY HEADLAND ISLAND connected by 3D Tidal Wooden Bridge (x=48..54, y=20..22)!
	_paint_bridge_rect(48, 20, 7, 3)
	_paint_rect(55, 17, 10, 7, S)

	_auto_rim_riverbanks()

	# 5. Curving cliff-top promenade, north pass and curb-ringed landings (no rectangles)
	_paint_path([[33.0, 0.0], [33.0, 3.0], [32.7, 5.4], [33.0, 7.6]], 2.0, R) # North pass road from Zone 1
	_paint_path([
		[7.5, 7.4], [11.5, 6.9], [16.0, 7.5], [20.5, 7.2], [25.0, 6.9],
		[29.5, 7.3], [33.0, 7.6], [37.0, 7.1], [41.5, 7.5], [45.5, 7.0]
	], 1.5, R)
	_paint_ellipse(16.0, 8.45, 2.4, 0.95, R)  # West beach stair head
	_paint_ellipse(33.0, 9.3, 2.5, 1.05, R)   # Wharf stair head
	_paint_path([[33.0, 12.6], [33.0, 14.0]], 2.0, R)
	_paint_ellipse(33.0, 15.4, 4.8, 2.9, Z)   # Fishbone-arch quay plaza on the sand
	_paint_path([[33.0, 16.8], [33.0, 18.2]], 2.0, R)
	_paint_ellipse(60.0, 13.3, 3.5, 1.7, Z)   # Headland lookout terrace

	_paint_stone_stairs(14, 9)  # West Beach Stairs (x=14..17, y=9..11)
	_paint_stone_stairs(31, 10) # Central Harbor Wharf Stairs (x=31..34, y=10..12)
	_paint_stone_stairs(58, 15) # Headland stairs (x=58..61, y=15..17)

	# 6. Sweeping sea-wall / bluff retaining walls
	var zone2_walls: Array = [
		{"pts": [[3.3, 10.0], [5.5, 9.45], [9.5, 8.85], [12.6, 9.0], [13.3, 9.0], [14.0, 9.0]], "height": 128.0, "taper_start": true, "taper_len": 1.8},
		{"pts": [[18.0, 9.0], [18.7, 9.0], [21.5, 9.35], [25.0, 10.15], [28.5, 10.2], [30.3, 10.0], [31.0, 10.0]], "height": 128.0},
		{"pts": [[35.0, 10.0], [35.7, 10.0], [39.0, 10.5], [43.5, 10.2], [47.5, 10.6], [50.0, 10.9]], "height": 128.0},
		{"pts": [[55.0, 15.35], [56.6, 15.1], [57.4, 15.0], [58.0, 15.0]], "height": 128.0},
		{"pts": [[62.0, 15.0], [62.6, 15.0], [64.0, 15.25], [65.0, 15.55]], "height": 128.0}
	]

	var beach_props: Array = [
		{"kind": "fishbone_arch", "cell": [32.5, 16.5]}, # Split Y-sorted base pillars + overhead bone arch!
		{
			"kind": "signpost",
			"variant": "crossroad",
			"cell": [29.2, 6.4],
			"lines": [
				"↑ 观海主镇",
				"← 月牙沙滩",
				"↓ 鱼骨码头"
			]
		},
		{
			"kind": "signpost",
			"variant": "coastal",
			"cell": [35.4, 21.6],
			"lines": [
				"← 栈桥岸钓",
				"→ 早市潜捕"
			]
		},
		{"kind": "campfire", "cell": [16.0, 22.5]},
		{"kind": "boat",     "cell": [48.2, 35.5]}, # Moored right alongside Deep-Water Trawler Pier!
		{"kind": "boat",     "cell": [26.8, 26.8], "flip": true}, # Repair boat moored right in Boatyard slipway!
		{"kind": "lamp",    "cell": [30.2, 4.8]},
		{"kind": "lamp",    "cell": [18.5, 6.2]},
		{"kind": "lamp",    "cell": [41.5, 6.2]},
		{"kind": "lamp",    "cell": [47.4, 19.5]},
		{"kind": "barrels", "cell": [36.5, 20.5], "width": 88.0},
		{"kind": "lamp",    "cell": [35.2, 18.8]},
		{"kind": "lamp",    "cell": [31.5, 25.5]},
		{"kind": "lamp",    "cell": [41.5, 25.5]},
		{"kind": "lamp",    "cell": [41.5, 38.0]},
		{"kind": "boulder", "cell": [6.5, 25.5],  "width": 110.0},
		{"kind": "boulder", "cell": [23.5, 26.5], "width": 102.0, "flip": true},
		{"kind": "boulder", "cell": [55.5, 23.2], "width": 104.0},
		{"kind": "tree", "cell": [5.5, 3.8]},  {"kind": "tree", "cell": [12.0, 3.8]},
		{"kind": "tree", "cell": [22.5, 3.8]}, {"kind": "tree", "cell": [39.5, 3.8]},
		{"kind": "tree", "cell": [46.5, 4.2]}, {"kind": "tree", "cell": [63.2, 9.5]}
	]
	for vs2 in [[0, 8.0], [1, 20.0], [1, 24.0], [1, 28.0], [2, 38.0], [2, 45.0], [3, 56.5]]:
		var wv2: Dictionary = zone2_walls[int(vs2[0])]
		var vx2 := float(vs2[1])
		beach_props.append({"kind": "cliff_vines", "cell": [vx2 - 0.5, _wall_top_y_at(wv2, vx2) - 0.3], "width": 144.0, "flip": int(vx2) % 2 == 0})

	return {
		"title": "鱼骨湾 · 月牙沙滩与灯笼鱼骨码头",
		"walls": zone2_walls,
		"flow_dir_x": 0.028,
		"forest_bounds": [
			[0, 0, 30, 2],
			[36, 0, 32, 2]
		],
		"spawns": {
			"default": [32.5, 7.5],
			"from_town": [32.5, 3.8],
			"from_main_street": [32.5, 3.8],
			"beach": [15.5, 19.5],
			"from_beach": [15.5, 19.5],
			"from_underwater": [43.0, 37.0]
		},
		"bridge_railings": [
			{"x": 48, "y": 20, "w": 7, "h": 3, "vertical": false}
		],
		"buildings": [
			{"key": "festival_pavilion", "cell": [8, 13],  "footprint": [6, 4], "label": "月牙沙滩节庆亭"},
			{"key": "boatyard",          "cell": [25, 18], "footprint": [6, 4], "label": "老匠人临水船坞"},
			{"key": "fish_market",       "cell": [38, 17], "footprint": [8, 5], "label": "灯笼鱼骨水产早市"},
			{"key": "lookout_shrine",    "cell": [57, 7],  "footprint": [5, 5], "label": "东岬骨铃观潮亭"}
		],
		"props": beach_props,
		"lanterns": [
			[16.0, 22.5, 1.9], [32.5, 16.5, 1.8], [41.5, 20.5, 2.1],
			[43.5, 38.0, 1.9], [32.5, 36.5, 1.5], [59.5, 12.0, 1.6]
		],
		"npcs": [
			{
				"id": "fishmonger",
				"name": "水产老板娘 · 阿珍",
				"cell": [40.5, 23.2],
				"waypoints": [[36.0, 23.2], [44.0, 23.2], [43.0, 29.5], [43.0, 23.2]],
				"speed": 56.0,
				"lines": [
					"哟，小掌柜来啦！咱们灯笼鱼头骨早市直接架在深水木桩码头上，海鱼刚下船就上摊！",
					"要是想省钱或者抓米其林二三星的野生传说鱼，顺着脚下长栈桥走到头就能上船潜海！"
				]
			},
			{
				"id": "captain",
				"name": "老匠人船坞 · 独眼海叔",
				"cell": [31.5, 23.2],
				"waypoints": [[29.5, 23.2], [32.5, 23.2], [32.5, 32.0], [32.5, 23.2]],
				"speed": 48.0,
				"lines": [
					"瞧见我船坞滑道口停着的那艘木渔船了吗？修船下水一步到位！",
					"等攒够了钱，来我船坞把你外祖父的旧鱼叉和船舱好好升个级！"
				]
			},
			{
				"id": "artist",
				"name": "社恐画师 · 小汐",
				"cell": [15.5, 7.5],
				"waypoints": [[10.5, 7.5], [15.5, 7.5], [15.5, 19.5], [19.5, 20.5], [15.5, 19.5], [15.5, 7.5]],
				"speed": 46.0,
				"lines": [
					"沿着海堤石阶走到月牙沙滩篝火旁，远处的灯笼鱼骨码头架在碧海波光上，怎么画都画不够呢。",
					"以后请我喝碗热鱼汤，我就去镇上帮你给海鲜老馆画整面海洋壁画！"
				]
			}
		],
		"exits": [
			{
				"target": "Zone1_OldMainStreet",
				"spawn": "from_harbor",
				"cell": [32.5, 0.5],
				"size": [230, 38],
				"label": "↑ 返回：鱼骨湾观海主镇",
				"badge_off": [-92, 18]
			}
		],
		"spots": [
			{"action": "dive_fishing",  "icon": "boatyard",     "label": "驾船潜海捕鱼", "cell": [43.5, 39.0], "radius": 68.0},
			{"action": "shore_fishing", "icon": "fishing_spot", "label": "长木码头岸钓", "cell": [32.5, 37.5], "radius": 64.0},
			{"action": "shore_fishing", "icon": "fishing_spot", "label": "月牙西滩岸钓", "cell": [12.0, 35.5], "radius": 64.0},
			{
				"action": "inspect",
				"building_key": "festival_pavilion",
				"label": "月牙沙滩节庆亭",
				"title": "月牙沙滩节庆亭",
				"portrait_id": "artist",
				"cell": [11.0, 17.6],
				"radius": 66.0,
				"lines": [
					"海风吹拂着红白遮阳伞与木栈台，每逢海鲜节庆全镇食客都会聚在这里品尝现烤渔获！"
				]
			},
			{
				"action": "inspect",
				"building_key": "boatyard",
				"label": "老匠人临水船坞",
				"title": "老匠人临水船坞",
				"portrait_id": "captain",
				"cell": [28.0, 22.6],
				"radius": 64.0,
				"lines": [
					"滑道口停泊着待修的木壳渔船，在此可升级深海鱼叉、氧气瓶与渔船货舱。"
				]
			},
			{
				"action": "inspect",
				"building_key": "fish_market",
				"label": "灯笼鱼骨水产早市",
				"title": "灯笼鱼骨水产早市",
				"portrait_id": "fishmonger",
				"cell": [42.0, 22.6],
				"radius": 68.0,
				"lines": [
					"巨大的深海灯笼鱼头骨下灯火通明，每日清晨可在此采购新鲜海产或出售多余渔获。"
				]
			},
			{
				"action": "inspect",
				"building_key": "lookout_shrine",
				"label": "东岬骨铃观潮亭",
				"title": "东岬骨铃观潮亭",
				"portrait_id": "captain",
				"cell": [59.5, 12.6],
				"radius": 62.0,
				"lines": [
					"跨过潮汐木桥、登上东岬崖顶石阶，象牙白的鱼骨风铃在海风中清脆作响。",
					"【明日海况预报】深海暖流靠近鱼骨湾，野生珍稀鱼群活跃度大幅提升！"
				]
			}
		]
	}

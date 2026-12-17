extends Node2D
class_name IllustratedStructures2D

## Crisp hand-painted 2D storybook architectural landmarks (warm-brown #3A281E ink outlines)
## matching the master harbor concept art:
## - "cottage": Protagonist's Seafood Cottage (red-tile roof, chimney + smoke, fish sign, porch, doghouse)
## - "lighthouse": Red-and-white striped coastal lighthouse with warm rotating beacon
## - "boat": Gently bobbing moored wooden rowboat in the L-pier cove
## - "garden_crops": Cabbages, pumpkins, carrots & scarecrow inside the fenced vegetable garden
## - "lantern": Warm-glowing wooden harbor lantern post

@export_enum("cottage", "lighthouse", "boat", "garden_crops", "lantern")
var kind: String = "cottage"

const INK := Color(0.227, 0.157, 0.118, 0.92)
var _time := 0.0
var _base_pos := Vector2.ZERO


func _ready() -> void:
	_base_pos = position


func _process(delta: float) -> void:
	_time += delta
	if kind == "boat":
		position.y = _base_pos.y + sin(_time * 2.1) * 2.8
		rotation = sin(_time * 1.4) * 0.022
		queue_redraw()
	elif kind == "cottage" or kind == "lighthouse" or kind == "lantern":
		queue_redraw()


func _draw() -> void:
	match kind:
		"cottage":
			_draw_cottage()
		"lighthouse":
			_draw_lighthouse()
		"boat":
			_draw_boat()
		"garden_crops":
			_draw_garden_crops()
		"lantern":
			_draw_lantern()


func _draw_cottage() -> void:
	# Soft ground contact shadow
	draw_set_transform(Vector2(-8, 12), -0.18, Vector2(1.0, 0.48))
	draw_circle(Vector2.ZERO, 132.0, Color(0.16, 0.18, 0.14, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Left attached storage shed
	var shed_wall := PackedVector2Array([Vector2(-152, -16), Vector2(-92, -38), Vector2(-92, 16), Vector2(-152, 36)])
	draw_colored_polygon(shed_wall, Color(0.84, 0.77, 0.65))
	draw_polyline(shed_wall + PackedVector2Array([shed_wall[0]]), INK, 2.5, true)
	var shed_roof := PackedVector2Array([Vector2(-162, -18), Vector2(-96, -54), Vector2(-84, -36), Vector2(-150, -4)])
	draw_colored_polygon(shed_roof, Color(0.75, 0.36, 0.22))
	draw_polyline(shed_roof + PackedVector2Array([shed_roof[0]]), INK, 2.5, true)

	# Left gable wall (warm cream plaster + timber frame)
	var left_wall := PackedVector2Array([Vector2(-98, -76), Vector2(-8, -42), Vector2(-8, 42), Vector2(-98, 6)])
	draw_colored_polygon(left_wall, Color(0.86, 0.80, 0.69))
	draw_polyline(left_wall + PackedVector2Array([left_wall[0]]), INK, 2.5, true)

	# Stone foundation base
	var left_base := PackedVector2Array([Vector2(-98, -6), Vector2(-8, 30), Vector2(-8, 44), Vector2(-98, 8)])
	draw_colored_polygon(left_base, Color(0.54, 0.50, 0.46))
	draw_polyline(left_base + PackedVector2Array([left_base[0]]), INK, 2.0, true)

	# Front wall facing bottom-right (warm cream + timber beams)
	var front_wall := PackedVector2Array([Vector2(-8, -42), Vector2(118, -88), Vector2(118, -4), Vector2(-8, 42)])
	draw_colored_polygon(front_wall, Color(0.92, 0.86, 0.74))
	draw_polyline(front_wall + PackedVector2Array([front_wall[0]]), INK, 2.5, true)

	# Wooden porch deck & steps facing bottom-right
	var porch := PackedVector2Array([Vector2(-8, 42), Vector2(118, -4), Vector2(138, 12), Vector2(12, 58)])
	draw_colored_polygon(porch, Color(0.68, 0.46, 0.28))
	draw_polyline(porch + PackedVector2Array([porch[0]]), INK, 2.5, true)

	# Front wooden steps
	for i in range(3):
		var oy := i * 7.0
		var ox := i * 8.0
		var step := PackedVector2Array([
			Vector2(54 + ox, 34 + oy), Vector2(92 + ox, 20 + oy),
			Vector2(98 + ox, 26 + oy), Vector2(60 + ox, 40 + oy)
		])
		draw_colored_polygon(step, Color(0.62, 0.42, 0.25))
		draw_polyline(step + PackedVector2Array([step[0]]), INK, 2.0, true)

	# Porch door & warm glowing windows
	var door := PackedVector2Array([Vector2(48, -26), Vector2(78, -37), Vector2(78, 12), Vector2(48, 23)])
	draw_colored_polygon(door, Color(0.58, 0.37, 0.21))
	draw_polyline(door + PackedVector2Array([door[0]]), INK, 2.5, true)

	var win := PackedVector2Array([Vector2(6, -12), Vector2(36, -23), Vector2(36, 4), Vector2(6, 15)])
	draw_colored_polygon(win, Color(0.98, 0.84, 0.48))
	draw_polyline(win + PackedVector2Array([win[0]]), INK, 2.2, true)
	draw_line(Vector2(21, -17), Vector2(21, 9), INK, 2.0)
	draw_line(Vector2(6, 1), Vector2(36, -10), INK, 2.0)

	# Porch handrail posts + red-white lifebuoy
	draw_line(Vector2(12, 58), Vector2(12, 16), Color(0.55, 0.36, 0.20), 5.0)
	draw_line(Vector2(136, 12), Vector2(136, -34), Color(0.55, 0.36, 0.20), 5.0)
	draw_line(Vector2(12, 34), Vector2(54, 18), Color(0.65, 0.44, 0.26), 4.0)
	draw_circle(Vector2(34, 34), 11.0, Color(0.92, 0.90, 0.84))
	draw_arc(Vector2(34, 34), 8.5, 0.0, TAU, 16, Color(0.84, 0.30, 0.22), 4.0)
	draw_circle(Vector2(34, 34), 4.5, Color(0.68, 0.46, 0.28))

	# Upper gable triangle (left-facing)
	var gable := PackedVector2Array([Vector2(-98, -76), Vector2(-56, -158), Vector2(-8, -42)])
	draw_colored_polygon(gable, Color(0.88, 0.82, 0.70))
	draw_polyline(gable + PackedVector2Array([gable[0]]), INK, 2.5, true)
	draw_circle(Vector2(-54, -106), 11.0, Color(0.42, 0.48, 0.50))
	draw_arc(Vector2(-54, -106), 11.0, 0.0, TAU, 16, INK, 2.2)

	# Main terracotta shingle roof (warm rust-orange with moss hints)
	var roof := PackedVector2Array([Vector2(-58, -162), Vector2(68, -200), Vector2(142, -88), Vector2(-6, -38)])
	draw_colored_polygon(roof, Color(0.77, 0.37, 0.22))
	# Shingle texture lines
	for row in range(1, 6):
		var t := float(row) / 6.0
		var p1 := Vector2(-58, -162).lerp(Vector2(-6, -38), t)
		var p2 := Vector2(68, -200).lerp(Vector2(142, -88), t)
		draw_line(p1, p2, Color(0.56, 0.24, 0.14, 0.65), 2.0)
	draw_polyline(roof + PackedVector2Array([roof[0]]), INK, 3.0, true)

	# Dormer window on roof
	var dormer := PackedVector2Array([Vector2(18, -148), Vector2(54, -158), Vector2(64, -124), Vector2(26, -112)])
	draw_colored_polygon(dormer, Color(0.90, 0.84, 0.72))
	draw_polyline(dormer + PackedVector2Array([dormer[0]]), INK, 2.2, true)
	var dormer_roof := PackedVector2Array([Vector2(8, -144), Vector2(40, -182), Vector2(72, -154)])
	draw_colored_polygon(dormer_roof, Color(0.72, 0.34, 0.20))
	draw_polyline(dormer_roof + PackedVector2Array([dormer_roof[0]]), INK, 2.4, true)

	# Carved wooden fish sign above porch
	var sign_rect := PackedVector2Array([Vector2(56, -72), Vector2(106, -90), Vector2(106, -68), Vector2(56, -50)])
	draw_colored_polygon(sign_rect, Color(0.84, 0.72, 0.54))
	draw_polyline(sign_rect + PackedVector2Array([sign_rect[0]]), INK, 2.2, true)
	draw_line(Vector2(66, -64), Vector2(96, -75), Color(0.45, 0.56, 0.62), 6.0)

	# Brick chimney + gently drifting animated smoke puffs
	var chim := PackedVector2Array([Vector2(-46, -188), Vector2(-24, -194), Vector2(-24, -144), Vector2(-46, -138)])
	draw_colored_polygon(chim, Color(0.68, 0.60, 0.52))
	draw_polyline(chim + PackedVector2Array([chim[0]]), INK, 2.4, true)
	for s in range(3):
		var phase := fmod(_time * 0.45 + float(s) * 0.33, 1.0)
		var puff_pos := Vector2(-34 + sin(phase * 5.0) * 8.0 + phase * 18.0, -196 - phase * 48.0)
		var puff_r := 7.0 + phase * 11.0
		var puff_a := sin(phase * PI) * 0.42
		draw_circle(puff_pos, puff_r, Color(0.95, 0.96, 0.94, puff_a))

	# Cute little red-roofed doghouse tucked by left wall
	var dh := PackedVector2Array([Vector2(-108, 12), Vector2(-78, 22), Vector2(-78, 42), Vector2(-108, 32)])
	draw_colored_polygon(dh, Color(0.86, 0.78, 0.66))
	draw_polyline(dh + PackedVector2Array([dh[0]]), INK, 2.0, true)
	var dh_roof := PackedVector2Array([Vector2(-114, 12), Vector2(-93, -4), Vector2(-72, 22)])
	draw_colored_polygon(dh_roof, Color(0.76, 0.36, 0.22))
	draw_polyline(dh_roof + PackedVector2Array([dh_roof[0]]), INK, 2.0, true)
	draw_circle(Vector2(-91, 30), 6.5, Color(0.24, 0.18, 0.14))

	# Leaning fishing rod against right porch post (signature detail from master concept art!)
	draw_line(Vector2(142, 14), Vector2(162, -46), Color(0.58, 0.40, 0.22), 3.0)
	draw_polyline(PackedVector2Array([Vector2(162, -46), Vector2(168, -24), Vector2(158, -4)]), Color(0.92, 0.94, 0.96, 0.75), 1.2, true)
	draw_circle(Vector2(158, -4), 3.0, Color(0.90, 0.28, 0.22))


func _draw_lighthouse() -> void:
	# Ground AO
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 34.0, Color(0.14, 0.18, 0.16, 0.32))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5 alternating red & cream stripes tapering up
	var heights := [0.0, -24.0, -48.0, -72.0, -96.0, -118.0]
	var widths := [26.0, 23.0, 20.5, 18.5, 16.5, 14.5]
	for i in range(5):
		var col := Color(0.78, 0.32, 0.22) if i % 2 == 0 else Color(0.94, 0.89, 0.78)
		var poly := PackedVector2Array([
			Vector2(-widths[i], heights[i]), Vector2(widths[i], heights[i]),
			Vector2(widths[i + 1], heights[i + 1]), Vector2(-widths[i + 1], heights[i + 1])
		])
		draw_colored_polygon(poly, col)
		draw_polyline(poly + PackedVector2Array([poly[0]]), INK, 2.2, true)

	# Lantern gallery & glowing warm glass room
	draw_rect(Rect2(-19, -124, 38, 7), Color(0.42, 0.34, 0.28))
	draw_rect(Rect2(-13, -142, 26, 18), Color(1.0, 0.90, 0.56))
	draw_rect(Rect2(-13, -142, 26, 18), INK, false, 2.0)

	# Warm pulsing beacon halo
	var glow_a := 0.22 + 0.08 * sin(_time * 2.2)
	draw_circle(Vector2(0, -133), 26.0, Color(1.0, 0.88, 0.48, glow_a))

	# Red dome cap
	var cap := PackedVector2Array([Vector2(-16, -142), Vector2(0, -158), Vector2(16, -142)])
	draw_colored_polygon(cap, Color(0.76, 0.30, 0.20))
	draw_polyline(cap + PackedVector2Array([cap[0]]), INK, 2.2, true)


func _draw_boat() -> void:
	# Water reflection / shadow
	draw_set_transform(Vector2(0, 12), 0.16, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 48.0, Color(0.08, 0.24, 0.28, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Wooden hull
	var hull := PackedVector2Array([
		Vector2(-48, -6), Vector2(-18, -22), Vector2(28, -14),
		Vector2(54, 4), Vector2(24, 22), Vector2(-24, 18)
	])
	draw_colored_polygon(hull, Color(0.68, 0.49, 0.32))
	draw_polyline(hull + PackedVector2Array([hull[0]]), INK, 2.5, true)

	# Inner deck recess & 2 wooden thwarts (benches)
	var inner := PackedVector2Array([
		Vector2(-38, -4), Vector2(-15, -15), Vector2(22, -8),
		Vector2(42, 4), Vector2(18, 14), Vector2(-18, 12)
	])
	draw_colored_polygon(inner, Color(0.50, 0.34, 0.20))
	draw_polyline(inner + PackedVector2Array([inner[0]]), INK, 1.8, true)
	draw_line(Vector2(-10, -12), Vector2(-14, 11), Color(0.74, 0.56, 0.38), 5.0)
	draw_line(Vector2(14, -8), Vector2(10, 13), Color(0.74, 0.56, 0.38), 5.0)


func _draw_garden_crops() -> void:
	# Lush cabbages (bottom-left row)
	var cabbage_pts := [Vector2(-44, 14), Vector2(-18, 24), Vector2(8, 34), Vector2(-24, 2), Vector2(2, 12)]
	for pt in cabbage_pts:
		draw_circle(pt + Vector2(0, 4), 12.0, Color(0.24, 0.34, 0.18, 0.35))
		draw_circle(pt, 11.5, Color(0.46, 0.68, 0.36))
		draw_circle(pt + Vector2(-2, -2), 7.5, Color(0.62, 0.82, 0.48))
		draw_arc(pt, 11.5, 0.0, TAU, 14, INK, 1.8)

	# Warm orange pumpkins (center-right row)
	var pumpkin_pts := [Vector2(16, -12), Vector2(42, -2), Vector2(30, 18), Vector2(56, 8)]
	for pt in pumpkin_pts:
		draw_circle(pt + Vector2(0, 4), 11.5, Color(0.26, 0.18, 0.10, 0.35))
		draw_circle(pt, 11.0, Color(0.88, 0.48, 0.16))
		draw_arc(pt, 11.0, 0.0, TAU, 14, INK, 1.8)
		draw_line(pt + Vector2(0, -9), pt + Vector2(3, -15), Color(0.32, 0.50, 0.22), 2.5)

	# Carrot tops (top row)
	for i in range(4):
		var pt := Vector2(-22 + i * 20, -28 + i * 7)
		draw_circle(pt, 5.0, Color(0.90, 0.50, 0.18))
		draw_line(pt, pt + Vector2(-5, -12), Color(0.38, 0.66, 0.30), 2.5)
		draw_line(pt, pt + Vector2(4, -13), Color(0.45, 0.72, 0.34), 2.5)

	# Charming little straw scarecrow
	var sc := Vector2(-36, -34)
	draw_line(sc + Vector2(0, 14), sc + Vector2(0, -26), Color(0.54, 0.36, 0.20), 4.0)
	draw_line(sc + Vector2(-18, -14), sc + Vector2(18, -14), Color(0.54, 0.36, 0.20), 3.5)
	draw_rect(Rect2(sc.x - 8, sc.y - 16, 16, 18), Color(0.38, 0.54, 0.68))
	draw_rect(Rect2(sc.x - 8, sc.y - 16, 16, 18), INK, false, 1.8)
	draw_circle(sc + Vector2(0, -24), 7.5, Color(0.90, 0.78, 0.56))
	draw_arc(sc + Vector2(0, -24), 7.5, 0.0, TAU, 12, INK, 1.8)
	var hat := PackedVector2Array([sc + Vector2(-14, -27), sc + Vector2(0, -39), sc + Vector2(14, -27)])
	draw_colored_polygon(hat, Color(0.86, 0.72, 0.38))
	draw_polyline(hat + PackedVector2Array([hat[0]]), INK, 1.8, true)

	# Wooden garden wheelbarrow outside the right garden fence (from master concept art!)
	var wb := Vector2(112, 34)
	var tray := PackedVector2Array([wb + Vector2(-22, -16), wb + Vector2(14, -24), wb + Vector2(22, -4), wb + Vector2(-12, 4)])
	draw_colored_polygon(tray, Color(0.68, 0.48, 0.29))
	draw_polyline(tray + PackedVector2Array([tray[0]]), INK, 1.8, true)
	draw_line(wb + Vector2(14, -14), wb + Vector2(36, -22), Color(0.56, 0.38, 0.22), 3.0)
	draw_circle(wb + Vector2(-18, 8), 8.5, Color(0.44, 0.30, 0.18))
	draw_arc(wb + Vector2(-18, 8), 8.5, 0.0, TAU, 12, INK, 1.8)


func _draw_lantern() -> void:
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 12.0, Color(0.14, 0.12, 0.10, 0.32))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Wooden post + hanging bracket
	draw_line(Vector2(0, 0), Vector2(0, -56), Color(0.46, 0.31, 0.19), 5.5)
	draw_line(Vector2(0, -54), Vector2(14, -50), Color(0.46, 0.31, 0.19), 4.0)
	draw_line(Vector2(0, 0), Vector2(0, -56), INK, 1.5)

	# Warm lantern glass + soft pulsing golden aura
	var pulse := 0.26 + 0.06 * sin(_time * 3.1)
	draw_circle(Vector2(14, -40), 28.0, Color(1.0, 0.74, 0.30, pulse))
	draw_circle(Vector2(14, -40), 14.0, Color(1.0, 0.86, 0.48, pulse * 1.4))
	draw_rect(Rect2(9, -46, 10, 12), Color(1.0, 0.88, 0.50))
	draw_rect(Rect2(9, -46, 10, 12), INK, false, 1.8)

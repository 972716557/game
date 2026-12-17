extends SceneTree

## Slices 1x4 horizontal NPC sheets into 4 uniform 320x520 transparent PNGs each,
## aligning every frame's bottom-center opaque feet to (160, 516) for zero jitter!

const OUT_W := 320
const OUT_H := 590
const FEET_Y := 584

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/npcs/sliced")
	for id in ["programmer", "fishmonger", "florist"]:
		_process_sheet(id, "res://assets/npcs/npc_%s_sheet.png" % id)
	quit(0)


func _process_sheet(id: String, path: String) -> void:
	var img := Image.new()
	if img.load(path) != OK:
		push_error("Failed to load " + path)
		return
	img.convert(Image.FORMAT_RGBA8)

	if img.get_pixel(0, 0).a > 0.5 and img.get_pixel(0, 0).r > 0.9:
		_flood_clear_white_bg(img)

	var w := img.get_width()
	var h := img.get_height()
	var col_w := w / 4
	print("Slicing ", id, " (", w, "x", h, ") -> 4 frames:")

	for i in range(4):
		var x0 := i * col_w
		var cw := (w - x0) if i == 3 else col_w
		var sub := img.get_region(Rect2i(x0, 0, cw, h))
		var used := sub.get_used_rect()
		if used.size.x == 0 or used.size.y == 0:
			continue
		var trimmed := sub.get_region(used)

		# Find horizontal center of feet in bottom 12% of trimmed sprite
		var foot_top := maxi(0, int(trimmed.get_height() * 0.88))
		var sum_x := 0.0
		var cnt := 0
		for fy in range(foot_top, trimmed.get_height()):
			for fx in range(trimmed.get_width()):
				if trimmed.get_pixel(fx, fy).a > 0.25:
					sum_x += float(fx)
					cnt += 1
		var feet_cx := int(round(sum_x / float(cnt))) if cnt > 0 else (trimmed.get_width() / 2)

		var out := Image.create(OUT_W, OUT_H, false, Image.FORMAT_RGBA8)
		var dst_x := clampi(OUT_W / 2 - feet_cx, 0, OUT_W - trimmed.get_width())
		var dst_y := clampi(FEET_Y - trimmed.get_height(), 0, OUT_H - trimmed.get_height())
		out.blit_rect(trimmed, Rect2i(0, 0, trimmed.get_width(), trimmed.get_height()), Vector2i(dst_x, dst_y))

		var out_path := "res://assets/npcs/sliced/npc_%s_frame_%d.png" % [id, i]
		out.save_png(out_path)
		print("  ", out_path, " (trimmed=", trimmed.get_size(), ", feet_cx=", feet_cx, ")")


func _flood_clear_white_bg(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue := PackedInt32Array()
	for x in range(w):
		queue.append(x)
		queue.append((h - 1) * w + x)
	for y in range(h):
		queue.append(y * w)
		queue.append(y * w + (w - 1))
	var head := 0
	while head < queue.size():
		var idx := queue[head]
		head += 1
		if visited[idx] == 1:
			continue
		visited[idx] = 1
		var px := idx % w
		var py := idx / w
		var c := img.get_pixel(px, py)
		if c.r > 0.90 and c.g > 0.90 and c.b > 0.90:
			img.set_pixel(px, py, Color(c.r, c.g, c.b, 0.0))
			if px > 0: queue.append(idx - 1)
			if px + 1 < w: queue.append(idx + 1)
			if py > 0: queue.append(idx - w)
			if py + 1 < h: queue.append(idx + w)

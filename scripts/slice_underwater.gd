extends SceneTree

## Headless Godot 4 tool script:
## Auto-slices diver_sprites.png, fish_sprites.png, and props_ui_sprites.png
## into assets/underwater/sliced/ with semantic filenames and manifest.json.

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/underwater/sliced")
	var manifest := {}

	manifest["diver"] = _slice_sheet(
		"res://assets/underwater/diver_sprites.png",
		["diver_0_swim", "diver_1_aim", "diver_2_thrust", "diver_3_flashlight", "diver_4_cling"],
		-16, 800, true
	)
	manifest["fish"] = _slice_sheet(
		"res://assets/underwater/fish_sprites.png",
		["fish_mackerel", "fish_seabass", "fish_sardine", "rare_0_camo", "rare_1_stunned", "rare_2_exhausted"],
		12, 500, false
	)
	manifest["props"] = _slice_sheet(
		"res://assets/underwater/props_ui_sprites.png",
		[
			"harpoon_wood", "harpoon_iron", "flashlight_prop", "light_cone",
			"rock_spike_0", "rock_spike_1", "urchin_0", "urchin_1",
			"ui_o2_bar", "ui_stamina_bar"
		],
		-2, 500, false
	)

	var f := FileAccess.open("res://assets/underwater/sliced/manifest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest, "\t"))
	f.close()
	print("Underwater slicing complete!")
	quit(0)


func _slice_sheet(path: String, names: Array, merge_pad: int, min_area: int, single_row: bool) -> Array:
	var img := Image.new()
	if img.load(path) != OK:
		push_error("Failed to load " + path)
		return []
	img.convert(Image.FORMAT_RGBA8)

	# If PNG has opaque white background, flood-fill key out exterior white while preserving interior whites (eyes/bubbles)
	if img.get_pixel(0, 0).a > 0.5 and img.get_pixel(0, 0).r > 0.9:
		_flood_clear_white_bg(img)

	var rects := _find_islands(img, merge_pad, min_area)
	if single_row:
		rects.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.position.x < b.position.x)
	else:
		# Sort by row band (140px bands) then left-to-right
		rects.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
			var ra := int(a.get_center().y / 200.0)
			var rb := int(b.get_center().y / 200.0)
			if ra != rb:
				return ra < rb
			return a.position.x < b.position.x
		)

	print(path, " -> detected ", rects.size(), " islands (expected ", names.size(), ")")
	var out: Array = []
	for i in range(rects.size()):
		var r: Rect2i = rects[i]
		var sub := img.get_region(r)
		var key: String = names[i] if i < names.size() else ("extra_%02d" % i)
		var out_path := "res://assets/underwater/sliced/%s.png" % key
		sub.save_png(out_path)
		print("  ", key, " -> ", r)
		out.append({"name": key, "path": out_path, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y})
	return out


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
		if c.r > 0.88 and c.g > 0.88 and c.b > 0.85:
			img.set_pixel(px, py, Color(c.r, c.g, c.b, 0.0))
			if px > 0: queue.append(idx - 1)
			if px + 1 < w: queue.append(idx + 1)
			if py > 0: queue.append(idx - w)
			if py + 1 < h: queue.append(idx + w)


func _find_islands(img: Image, merge_pad: int, min_area: int) -> Array[Rect2i]:
	var w := img.get_width()
	var h := img.get_height()
	var sw := w / 2
	var sh := h / 2
	var mask := PackedByteArray()
	mask.resize(sw * sh)
	for y in range(sh):
		for x in range(sw):
			var a := maxf(
				maxf(img.get_pixel(x * 2, y * 2).a, img.get_pixel(min(w - 1, x * 2 + 1), y * 2).a),
				maxf(img.get_pixel(x * 2, min(h - 1, y * 2 + 1)).a, img.get_pixel(min(w - 1, x * 2 + 1), min(h - 1, y * 2 + 1)).a)
			)
			mask[y * sw + x] = 1 if a > 0.06 else 0

	var visited := PackedByteArray()
	visited.resize(sw * sh)
	var raw_rects: Array[Rect2i] = []
	var queue := PackedInt32Array()

	for sy in range(sh):
		for sx in range(sw):
			var idx := sy * sw + sx
			if mask[idx] == 0 or visited[idx] == 1:
				continue
			visited[idx] = 1
			queue.clear()
			queue.append(idx)
			var head := 0
			var min_x := sx; var max_x := sx
			var min_y := sy; var max_y := sy
			var count := 0
			while head < queue.size():
				var cur := queue[head]
				head += 1
				count += 1
				var cx := cur % sw
				var cy := cur / sw
				if cx < min_x: min_x = cx
				if cx > max_x: max_x = cx
				if cy < min_y: min_y = cy
				if cy > max_y: max_y = cy
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dy == 0: continue
						var nx := cx + dx
						var ny := cy + dy
						if nx >= 0 and nx < sw and ny >= 0 and ny < sh:
							var nidx := ny * sw + nx
							if mask[nidx] == 1 and visited[nidx] == 0:
								visited[nidx] = 1
								queue.append(nidx)
			if count * 4 >= min_area:
				raw_rects.append(Rect2i(min_x * 2, min_y * 2, (max_x - min_x + 1) * 2, (max_y - min_y + 1) * 2))

	# Merge nearby islands only when merge_pad >= 0
	if merge_pad < 0:
		return raw_rects
	var merged := true
	while merged:
		merged = false
		for i in range(raw_rects.size()):
			for j in range(i + 1, raw_rects.size()):
				if raw_rects[i].grow(merge_pad).intersects(raw_rects[j]):
					raw_rects[i] = raw_rects[i].merge(raw_rects[j])
					raw_rects.remove_at(j)
					merged = true
					break
			if merged:
				break
	return raw_rects

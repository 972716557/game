extends SceneTree

## Headless Godot 4 tool script:
## Detects connected opaque islands in each 1024x576 transparent layer PNG,
## crops every individual prop cleanly into assets/layers/cropped/,
## and writes assets/layers/cropped/manifest.json with exact original coordinates!

const LAYERS := [
	{"name": "cottage", "path": "res://assets/layers/raw/layer_cottage.png", "merge_pad": 12, "min_area": 400},
	{"name": "garden_fences", "path": "res://assets/layers/raw/layer_garden_fences.png", "merge_pad": 4, "min_area": 180},
	{"name": "pier_boat", "path": "res://assets/layers/raw/layer_pier_boat.png", "merge_pad": 4, "min_area": 300},
	{"name": "foliage_props", "path": "res://assets/layers/raw/layer_foliage_props.png", "merge_pad": -1, "min_area": 120},
	{"name": "characters", "path": "res://assets/layers/raw/layer_characters.png", "merge_pad": 6, "min_area": 150}
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/layers/cropped")
	var manifest: Array = []

	for cfg in LAYERS:
		var img := Image.new()
		var err := img.load(cfg["path"])
		if err != OK:
			push_error("Failed to load " + cfg["path"])
			continue
		img.convert(Image.FORMAT_RGBA8)
		var rects := _find_islands(img, cfg["merge_pad"], cfg["min_area"])
		print("Layer %s -> %d cropped sprites" % [cfg["name"], rects.size()])

		for i in range(rects.size()):
			var r: Rect2i = rects[i]
			var sub := img.get_region(r)
			var out_rel := "res://assets/layers/cropped/%s_%02d.png" % [cfg["name"], i]
			sub.save_png(out_rel)
			manifest.append({
				"layer": cfg["name"],
				"index": i,
				"path": out_rel,
				"x": r.position.x,
				"y": r.position.y,
				"w": r.size.x,
				"h": r.size.y
			})

	var f := FileAccess.open("res://assets/layers/cropped/manifest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest, "\t"))
	f.close()
	print("Saved manifest with %d total cropped sprites." % manifest.size())
	quit(0)


func _find_islands(img: Image, merge_pad: int, min_area: int) -> Array[Rect2i]:
	var w := img.get_width()
	var h := img.get_height()
	# Downsample by 2x for ultra-fast BFS connected-component detection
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
			mask[y * sw + x] = 1 if a > 0.08 else 0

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
			var q_head := 0
			var min_x := sx
			var max_x := sx
			var min_y := sy
			var max_y := sy

			while q_head < queue.size():
				var cur := queue[q_head]
				q_head += 1
				var cx := cur % sw
				var cy := cur / sw
				if cx < min_x: min_x = cx
				if cx > max_x: max_x = cx
				if cy < min_y: min_y = cy
				if cy > max_y: max_y = cy

				for dy in range(-1, 2):
					var ny := cy + dy
					if ny < 0 or ny >= sh: continue
					for dx in range(-1, 2):
						var nx := cx + dx
						if nx < 0 or nx >= sw: continue
						var nidx := ny * sw + nx
						if mask[nidx] == 1 and visited[nidx] == 0:
							visited[nidx] = 1
							queue.append(nidx)

			var rx := maxi(0, min_x * 2 - 2)
			var ry := maxi(0, min_y * 2 - 2)
			var rx2 := mini(w, (max_x + 1) * 2 + 2)
			var ry2 := mini(h, (max_y + 1) * 2 + 2)
			var rect := Rect2i(rx, ry, rx2 - rx, ry2 - ry)
			if rect.size.x * rect.size.y >= min_area:
				raw_rects.append(rect)

	# Merge rects within merge_pad pixels (skip if merge_pad < 0 so diagonal trees/lamps stay separate for accurate Y-Sort)
	if merge_pad < 0:
		return raw_rects
	var merged := true
	while merged:
		merged = false
		var i := 0
		while i < raw_rects.size():
			var j := i + 1
			while j < raw_rects.size():
				var expanded := raw_rects[i].grow(merge_pad)
				if expanded.intersects(raw_rects[j]):
					raw_rects[i] = raw_rects[i].merge(raw_rects[j])
					raw_rects.remove_at(j)
					merged = true
				else:
					j += 1
			i += 1

	return raw_rects

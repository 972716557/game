extends SceneTree

## 4x Lanczos upscale + gentle edge-preserving unsharp mask -> town_base_map_hd.png (4096x2304)
## + lossless 3x2 chunk export to assets/town/map_chunks/chunk_{c}_{r}.png

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/town/map_chunks")
	var src := Image.new()
	if src.load("res://assets/town/town_base_map.jpg") != OK:
		push_error("Failed to load town_base_map.jpg")
		quit(1)
		return
	src.convert(Image.FORMAT_RGBA8)

	var w := src.get_width() * 4  # 4096
	var h := src.get_height() * 4 # 2304
	src.resize(w, h, Image.INTERPOLATE_LANCZOS)

	# Gentle edge-preserving unsharp mask (fast byte-buffer pass)
	var bytes := src.get_data()
	var out_bytes := bytes.duplicate()
	var stride := w * 4
	var amount := 0.36
	for y in range(1, h - 1):
		var row_off := y * stride
		for x in range(1, w - 1):
			var p := row_off + x * 4
			for c in range(3):
				var center := float(bytes[p + c])
				var blur := (
					float(bytes[p - 4 + c]) + float(bytes[p + 4 + c])
					+ float(bytes[p - stride + c]) + float(bytes[p + stride + c])
				) * 0.25
				var diff := center - blur
				if absf(diff) > 3.0: # preserve smooth gradients, sharpen ink & stone edges
					out_bytes[p + c] = clampi(int(round(center + diff * amount)), 0, 255)

	var hd := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out_bytes)
	hd.save_png("res://assets/town/town_base_map_hd.png")
	print("Saved HD map: ", w, "x", h)

	var cols := 3
	var rows := 2
	var cw := w / cols
	var ch := h / rows
	for r in range(rows):
		for c in range(cols):
			var x0 := c * cw
			var y0 := r * ch
			var rw := (w - x0) if c == cols - 1 else cw
			var rh := (h - y0) if r == rows - 1 else ch
			var chunk := hd.get_region(Rect2i(x0, y0, rw, rh))
			var out_path := "res://assets/town/map_chunks/chunk_%d_%d.png" % [c, r]
			chunk.save_png(out_path)
			print("  Saved ", out_path, " (", rw, "x", rh, ")")

	quit(0)

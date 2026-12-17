extends Node

## Stardew-style 1:1 HD Multi-Scene Manager:
## Handles 0.25s black fade-out -> scene swap -> spawn point placement -> 0.25s fade-in,
## plus automatic region banner display and anti-retrigger cooldown.

const SCENES := {
	"Zone1_OldMainStreet": "res://scenes/zones/Zone1_OldMainStreet.tscn",
	"Zone2_FishboneHarbor": "res://scenes/zones/Zone2_FishboneHarbor.tscn",
	"Zone3_UptownCivic": "res://scenes/zones/Zone3_UptownCivic.tscn",
	"Zone4_SeawallBeach": "res://scenes/zones/Zone4_SeawallBeach.tscn",
	"CottageInterior": "res://scenes/CottageInterior.tscn",
	"HomeCottage": "res://scenes/HomeCottage.tscn",
	"TownSquare": "res://scenes/TownSquare.tscn",
	"HarborPier": "res://scenes/HarborPier.tscn"
}

const ZONE_NAMES := {
	"Zone1_OldMainStreet": "鱼骨湾小镇",
	"Zone2_FishboneHarbor": "鱼骨湾 · 大海滩与水产码头",
	"Zone3_UptownCivic": "鱼骨湾小镇 · 镇北高地",
	"Zone4_SeawallBeach": "鱼骨湾 · 大海滩与节庆湾",
	"CottageInterior": "外祖父的海鲜老馆 · 室内",
	"HomeCottage": "渔屋家园",
	"TownSquare": "小镇中心广场",
	"HarborPier": "渔港码头"
}

var current_scene_key: String = "Zone1_OldMainStreet"
var pending_spawn_key: String = "default"
var _is_transitioning: bool = false
var _cooldown: float = 0.0

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect


func _ready() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "SceneFadeLayer"
	_fade_layer.layer = 95
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.anchors_preset = Control.PRESET_FULL_RECT
	_fade_rect.anchor_right = 1.0
	_fade_rect.anchor_bottom = 1.0
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.04, 0.05, 0.08, 0.0)
	_fade_rect.visible = false
	_fade_layer.add_child(_fade_rect)


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)


func can_trigger_exit() -> bool:
	return not _is_transitioning and _cooldown <= 0.0


func go_to(scene_key: String, spawn_key: String = "default") -> void:
	if _is_transitioning or _cooldown > 0.0:
		return
	if not SCENES.has(scene_key):
		push_warning("Unknown scene_key: " + scene_key)
		return

	_is_transitioning = true
	current_scene_key = scene_key
	pending_spawn_key = spawn_key

	_fade_rect.visible = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.25).set_ease(Tween.EASE_IN_OUT)
	await tw.finished

	get_tree().change_scene_to_file(SCENES[scene_key])
	await get_tree().process_frame
	await get_tree().process_frame

	var tw2 := create_tween()
	tw2.tween_property(_fade_rect, "color:a", 0.0, 0.25).set_ease(Tween.EASE_OUT)
	await tw2.finished

	_fade_rect.visible = false
	_cooldown = 0.55
	_is_transitioning = false


static func make_exit_badge(text: String, pos_offset: Vector2 = Vector2(-56, -48)) -> Control:
	var stm_script := preload("res://scripts/SceneTransitionManager.gd")
	var theme_res := preload("res://scripts/ArtTheme.gd").get_active()
	var ui_paths: Dictionary = theme_res.get_signboard_ui_paths() if (theme_res != null and theme_res.has_method("get_signboard_ui_paths")) else {}
	var plaque_tex: Texture2D = stm_script.load_tex(str(ui_paths.get("plaque_base", "")))

	var bw := clampf(float(text.length()) * 16.5 + 64.0, 210.0, 310.0)
	var bh := roundf(bw * (131.0 / 480.0))

	var holder := Control.new()
	holder.name = "WoodenExitPlaque"
	holder.position = pos_offset
	holder.size = Vector2(bw, bh)
	holder.custom_minimum_size = Vector2(bw, bh)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.z_index = 24

	if plaque_tex != null:
		var sh := TextureRect.new()
		sh.texture = plaque_tex
		sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh.stretch_mode = TextureRect.STRETCH_SCALE
		sh.position = Vector2(1.0, 4.0)
		sh.size = Vector2(bw, bh)
		sh.modulate = Color(0.05, 0.04, 0.03, 0.36)
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(sh)

		var bg := TextureRect.new()
		bg.texture = plaque_tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.size = Vector2(bw, bh)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(bg)

	var lbl := Label.new()
	lbl.text = text.strip_edges()
	lbl.position = Vector2(bw * 0.11, 0.0)
	lbl.size = Vector2(bw * 0.84, bh)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	lbl.add_theme_color_override("font_outline_color", Color(0.24, 0.14, 0.08, 1.0))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(lbl)

	var tw := holder.create_tween().set_loops()
	tw.tween_property(holder, "position:y", pos_offset.y - 4.0, 0.95).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(holder, "position:y", pos_offset.y, 0.95).set_ease(Tween.EASE_IN_OUT)
	return holder

extends Node

## Manages Land (45-deg Harbor) <-> Underwater (Side-Scrolling Fishing) transitions,
## persistent player state (day, coins, inventory), and the 0.6s Bubble Wipe overlay.

var day: int = 1
var coins: int = 580
var inventory: Dictionary = {
	"shell": 0,
	"starfish": 0,
	"mackerel": 0,
	"seabass": 0,
	"sardine": 0,
	"snapper": 0,
	"puffer": 0,
	"rare_abyss_perch": 0
}

var spawn_at_pier_end: bool = false
var pending_return_summary: Dictionary = {}
var _is_transitioning: bool = false

var _overlay_layer: CanvasLayer
var _wipe_rect: ColorRect
var _wipe_progress: float = 0.0
var _bubbles: Array[Dictionary] = []


func _ready() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "BubbleWipeLayer"
	_overlay_layer.layer = 100
	add_child(_overlay_layer)

	_wipe_rect = ColorRect.new()
	_wipe_rect.anchors_preset = Control.PRESET_FULL_RECT
	_wipe_rect.anchor_right = 1.0
	_wipe_rect.anchor_bottom = 1.0
	_wipe_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe_rect.color = Color(0.08, 0.36, 0.46, 0.0)
	_wipe_rect.visible = false
	_overlay_layer.add_child(_wipe_rect)


func _process(delta: float) -> void:
	if not _wipe_rect.visible:
		return
	for b in _bubbles:
		b["pos"].y -= b["speed"] * delta
		b["pos"].x += sin(Time.get_ticks_msec() * 0.006 + b["phase"]) * 24.0 * delta
	_wipe_rect.queue_redraw()


func transition_to_underwater() -> void:
	if _is_transitioning:
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_bgm("underwater")
	_run_bubble_wipe("res://scenes/UnderwaterScene.tscn")


func transition_to_land(session_catches: Dictionary = {}, emergency: bool = false) -> void:
	if _is_transitioning:
		return
	var final_catches := session_catches.duplicate()
	if emergency:
		# Lose half of unbanked normal catches on O2 depletion
		for k in ["mackerel", "seabass", "sardine"]:
			if final_catches.has(k):
				final_catches[k] = int(floor(float(final_catches[k]) * 0.5))

	for k in final_catches:
		inventory[k] = int(inventory.get(k, 0)) + int(final_catches[k])

	var earned := (
		int(final_catches.get("mackerel", 0)) * 25
		+ int(final_catches.get("seabass", 0)) * 35
		+ int(final_catches.get("sardine", 0)) * 15
		+ int(final_catches.get("rare_abyss_perch", 0)) * 220
	)
	coins += earned
	spawn_at_pier_end = true
	var sm := get_node_or_null("/root/SceneManager")
	if sm != null:
		sm.current_scene_key = "Zone2_FishboneHarbor"
		sm.pending_spawn_key = "from_underwater"
	pending_return_summary = {
		"catches": final_catches,
		"earned": earned,
		"emergency": emergency
	}
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_bgm("harbor")
	_run_bubble_wipe("res://scenes/zones/Zone2_FishboneHarbor.tscn")


func add_land_pickup(item_id: String, value: int) -> void:
	inventory[item_id] = int(inventory.get(item_id, 0)) + 1
	coins += value


func _run_bubble_wipe(target_scene: String) -> void:
	_is_transitioning = true
	_bubbles.clear()
	for i in range(42):
		_bubbles.append({
			"pos": Vector2(randf_range(0.0, 1280.0), randf_range(640.0, 960.0)),
			"radius": randf_range(10.0, 34.0),
			"speed": randf_range(420.0, 780.0),
			"phase": randf_range(0.0, TAU)
		})

	if not _wipe_rect.draw.is_connected(_draw_bubbles):
		_wipe_rect.draw.connect(_draw_bubbles)

	_wipe_rect.visible = true
	_wipe_progress = 0.0

	var tw := create_tween()
	tw.tween_method(_set_wipe_alpha, 0.0, 1.0, 0.30).set_ease(Tween.EASE_IN_OUT)
	await tw.finished

	get_tree().change_scene_to_file(target_scene)
	await get_tree().process_frame

	var tw2 := create_tween()
	tw2.tween_method(_set_wipe_alpha, 1.0, 0.0, 0.30).set_ease(Tween.EASE_OUT)
	await tw2.finished

	_wipe_rect.visible = false
	_is_transitioning = false


func _set_wipe_alpha(a: float) -> void:
	_wipe_progress = a
	_wipe_rect.color = Color(0.07, 0.35, 0.45, a * 0.92)


static func load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res
	var img := Image.new()
	if img.load(path) == OK:
		return ImageTexture.create_from_image(img)
	return null


func _draw_bubbles() -> void:
	var a := clampf(_wipe_progress * 1.2, 0.0, 1.0)
	for b in _bubbles:
		var p: Vector2 = b["pos"]
		var r: float = b["radius"]
		_wipe_rect.draw_circle(p, r, Color(0.58, 0.90, 0.96, 0.35 * a))
		_wipe_rect.draw_arc(p, r, 0.0, TAU, 18, Color(0.92, 0.99, 1.0, 0.78 * a), 2.0)
		_wipe_rect.draw_circle(p + Vector2(-r * 0.32, -r * 0.32), r * 0.22, Color(1.0, 1.0, 1.0, 0.72 * a))

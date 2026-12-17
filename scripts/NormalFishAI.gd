extends Node2D
class_name NormalFishAI

## Patrolling open-water fish: one-hit harpoon capture with 0.05s hit-stop & bubble burst.

const STM := preload("res://scripts/SceneTransitionManager.gd")

const SPECIES := {
	"mackerel": {"name": "青花鱼", "tex": "res://assets/underwater/sliced/fish_mackerel.png", "scale": 0.30, "speed": 95.0},
	"seabass": {"name": "条纹海鲈", "tex": "res://assets/underwater/sliced/fish_seabass.png", "scale": 0.34, "speed": 78.0},
	"sardine": {"name": "沙丁鱼", "tex": "res://assets/underwater/sliced/fish_sardine.png", "scale": 0.28, "speed": 115.0}
}

var fish_id: String = "mackerel"
var display_name: String = "青花鱼"
var patrol_min_x: float = 240.0
var patrol_max_x: float = 920.0
var base_y: float = 340.0

var _speed: float = 95.0
var _dir: float = 1.0
var _time: float = 0.0
var _phase: float = 0.0
var _sprite: Sprite2D
var _caught: bool = false


func setup(species_id: String, start_pos: Vector2, min_x: float, max_x: float, start_dir: float = 1.0) -> void:
	fish_id = species_id
	position = start_pos
	base_y = start_pos.y
	patrol_min_x = min_x
	patrol_max_x = max_x
	_dir = start_dir
	_phase = randf_range(0.0, TAU)


func _ready() -> void:
	var cfg: Dictionary = SPECIES.get(fish_id, SPECIES["mackerel"])
	display_name = cfg["name"]
	_speed = float(cfg["speed"]) * randf_range(0.88, 1.15)

	_sprite = Sprite2D.new()
	_sprite.texture = STM.load_tex(cfg["tex"])
	var sc := float(cfg["scale"])
	_sprite.scale = Vector2(sc, sc)
	_sprite.flip_h = (_dir > 0.0) # Source sprites face left
	add_child(_sprite)

	var hurt := Area2D.new()
	hurt.name = "FishHurtbox"
	hurt.collision_layer = 32
	hurt.collision_mask = 0
	var cs := CollisionShape2D.new()
	var cap := CapsuleShape2D.new()
	cap.radius = 16.0
	cap.height = 56.0
	cs.shape = cap
	cs.rotation = PI * 0.5
	hurt.add_child(cs)
	add_child(hurt)


func _physics_process(delta: float) -> void:
	if _caught:
		return
	_time += delta
	position.x += _dir * _speed * delta
	position.y = base_y + sin(_time * 2.4 + _phase) * 18.0
	if position.x >= patrol_max_x:
		position.x = patrol_max_x
		_dir = -1.0
	elif position.x <= patrol_min_x:
		position.x = patrol_min_x
		_dir = 1.0
	_sprite.flip_h = (_dir > 0.0)
	_sprite.scale.y = SPECIES[fish_id]["scale"] * (1.0 + sin(_time * 8.0 + _phase) * 0.04)


func on_harpoon_hit(diver: Node2D) -> void:
	if _caught:
		return
	_caught = true
	diver.register_catch(fish_id, display_name)

	# 0.05s hit-stop + bubble pop
	if diver.world_ref != null and diver.world_ref.has_method("spawn_bubble_burst"):
		diver.world_ref.spawn_bubble_burst(global_position, 10)
		diver.world_ref.shake_camera(3.5, 0.10)

	Engine.time_scale = 0.05
	await get_tree().create_timer(0.05, true, false, true).timeout
	Engine.time_scale = 1.0
	queue_free()

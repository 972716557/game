extends Resource
class_name ArtTheme

## Style-Swappable Art Theme Registry (100% Hand-Painted Woodcut-Gouache Master Atlas + Directional Sprites).
## All runtime character & companion directional sets (`idle_down`, `idle_up`, `walk_down_0..3`, `walk_up_0..3`)
## follow ONE canonical rule: unflipped (`flip_h = false`) faces RIGHT (+X), flipped (`flip_h = true`) faces LEFT (-X).

const ACTIVE_THEME_ID := "anglerfish_woodcut"
const TILE_SIZE := 64

const TILE_WATER     := 0 # 4x4 at (0,0)   - Solid water collision (unless bridged)
const TILE_SAND      := 1 # 4x4 at (4,0)   - Walkable beach sand
const TILE_GRASS     := 2 # 4x4 at (8,0)+(8,8)+(12,8) - 3 spot-free variants
const TILE_ROAD      := 3 # 4x4 at (12,0)  - Walkable cobblestone street
const TILE_PIER      := 4 # 4x4 at (0,4)   - Walkable wooden pier / bridge deck
const TILE_PLAZA     := 5 # 4x4 at (4,4)   - Walkable warm stone plaza
const TILE_SOIL      := 6 # 4x4 at (8,4)   - Walkable coastal dirt path
const TILE_CLIFF     := 7 # 4x2 at (12,4)  - Solid stacked stone terrace wall
const TILE_STAIRS    := 8 # 4x3 at (0,8)   - Walkable carved stone stairs
const TILE_RIVERBANK := 9 # 4x4 at (4,8)   - Walkable sloped pebble-earth riverbank

@export var theme_id: String = ACTIVE_THEME_ID
@export var display_name: String = "巨兽鱼骨港 · 木刻水粉"
@export var tileset_atlas_path: String = ""
@export var water_seamless_path: String = ""
@export var lantern_color: Color = Color(0.96, 0.72, 0.27, 0.42)
@export var outline_color: Color = Color(0.14, 0.12, 0.11, 0.85)
@export var building_sprite_paths: Dictionary = {}
@export var prop_sprite_paths: Dictionary = {}
@export var detail_sprite_paths: Dictionary = {}
@export var npc_sprite_paths: Dictionary = {}
@export var npc_directional_paths: Dictionary = {}
@export var shiba_directional_paths: Dictionary = {}
@export var hero_fishing_paths: Dictionary = {}
@export var caught_fish_paths: Dictionary = {}
@export var swimming_fish_paths: Dictionary = {}
@export var signboard_ui_paths: Dictionary = {}
@export var seagull_sprite_paths: Dictionary = {}


static func get_active() -> Resource:
	var t := new()
	t.theme_id = ACTIVE_THEME_ID
	var base := "res://assets/themes/%s" % ACTIVE_THEME_ID
	t.tileset_atlas_path = "%s/tileset_master.png" % base
	t.water_seamless_path = "%s/water_seamless.png" % base

	t.building_sprite_paths = {
		"tavern_0star":      "%s/buildings/bldg_tavern_0star.png" % base,
		"tavern_3star":      "%s/buildings/bldg_tavern_3star.png" % base,
		"noodle_shop":       "%s/buildings/bldg_noodle_shop.png" % base,
		"flower_shop":       "%s/buildings/bldg_flower_shop.png" % base,
		"rival_plot":        "%s/buildings/bldg_rival_plot.png" % base,
		"bank":              "%s/buildings/bldg_bank.png" % base,
		"town_hall":         "%s/buildings/bldg_town_hall.png" % base,
		"clinic":            "%s/buildings/bldg_clinic.png" % base,
		"fish_market":       "%s/buildings/bldg_fish_market.png" % base,
		"boatyard":          "%s/buildings/bldg_boatyard.png" % base,
		"festival_pavilion": "%s/buildings/bldg_festival_pavilion.png" % base,
		"lookout_shrine":    "%s/buildings/bldg_lookout_shrine.png" % base
	}

	t.prop_sprite_paths = {
		"fishbone_arch": "%s/props/prop_fishbone_arch.png" % base,
		"tree":          "%s/props/prop_tree.png" % base,
		"fountain":      "%s/props/prop_fountain.png" % base,
		"boat":          "%s/props/prop_boat.png" % base,
		"lamp":          "%s/props/prop_lamp.png" % base,
		"campfire":      "%s/props/prop_campfire.png" % base,
		"bush":          "%s/props/prop_bush.png" % base,
		"planter":       "%s/props/prop_planter.png" % base,
		"barrels":       "%s/props/prop_barrels.png" % base,
		"notice_board":  "%s/props/prop_notice_board.png" % base,
		"cliff_vines":   "%s/props/prop_cliff_vines.png" % base,
		"boulder":       "%s/props/prop_boulder.png" % base,
		"signpost_crossroad": "%s/props/prop_signpost_crossroad.png" % base,
		"signpost_coastal":   "%s/props/prop_signpost_coastal.png" % base,
		# Hillside-compound yard clutter
		"bicycle":  "%s/props/prop_bicycle.png" % base,
		"firewood": "%s/props/prop_firewood.png" % base,
		"bench":    "%s/props/prop_bench.png" % base,
		"pots":     "%s/props/prop_pots.png" % base,
		"flowers":  "%s/props/prop_flowers.png" % base,
		"ivy":      "%s/props/prop_ivy.png" % base
	}

	t.detail_sprite_paths = {
		"grass_tuft":  "%s/details/detail_grass_tuft.png" % base,
		"wildflowers": "%s/details/detail_wildflowers.png" % base,
		"pebbles":     "%s/details/detail_pebbles.png" % base,
		"clover":      "%s/details/detail_clover.png" % base
	}

	t.npc_sprite_paths = {
		"protagonist_young": "%s/npcs/walk/npc_protagonist_young_idle_down.png" % base,
		"protagonist_old":   "%s/npcs/npc_protagonist_old.png" % base,
		"programmer":        "%s/npcs/walk/npc_programmer_idle_down.png" % base,
		"noodle_boss":       "%s/npcs/walk/npc_noodle_boss_idle_down.png" % base,
		"florist":           "%s/npcs/walk/npc_florist_idle_down.png" % base,
		"michelin_critic":   "%s/npcs/walk/npc_michelin_critic_idle_down.png" % base,
		"doctor":            "%s/npcs/walk/npc_doctor_idle_down.png" % base,
		"fishmonger":        "%s/npcs/walk/npc_fishmonger_idle_down.png" % base,
		"captain":           "%s/npcs/walk/npc_captain_idle_down.png" % base,
		"artist":            "%s/npcs/walk/npc_artist_idle_down.png" % base
	}

	t.npc_directional_paths = {}
	for cid in ["protagonist_young", "programmer", "noodle_boss", "florist", "michelin_critic", "doctor", "fishmonger", "captain", "artist"]:
		var down_arr: Array[String] = []
		var up_arr: Array[String] = []
		for fi in range(4):
			down_arr.append("%s/npcs/walk/npc_%s_walk_down_%d.png" % [base, cid, fi])
			up_arr.append("%s/npcs/walk/npc_%s_walk_up_%d.png" % [base, cid, fi])
		t.npc_directional_paths[cid] = {
			"idle_down": "%s/npcs/walk/npc_%s_idle_down.png" % [base, cid],
			"idle_up":   "%s/npcs/walk/npc_%s_idle_up.png" % [base, cid],
			"walk_down": down_arr,
			"walk_up":   up_arr
		}

	var s_down: Array[String] = []
	var s_up: Array[String] = []
	var s_sleep: Array[String] = []
	for fi in range(4):
		s_down.append("%s/npcs/walk/shiba_walk_down_%d.png" % [base, fi])
		s_up.append("%s/npcs/walk/shiba_walk_up_%d.png" % [base, fi])
		s_sleep.append("%s/npcs/walk/shiba_sleep_%d.png" % [base, fi])
	t.shiba_directional_paths = {
		"idle_down": "%s/npcs/walk/shiba_idle_down.png" % base,
		"idle_up":   "%s/npcs/walk/shiba_idle_up.png" % base,
		"walk_down": s_down,
		"walk_up":   s_up,
		"sleep":     s_sleep
	}

	t.hero_fishing_paths = {
		"cast":    "%s/npcs/fishing/hero_fish_cast.png" % base,
		"wait":    "%s/npcs/fishing/hero_fish_wait.png" % base,
		"pull":    "%s/npcs/fishing/hero_fish_pull.png" % base,
		"showoff": "%s/npcs/fishing/hero_fish_showoff.png" % base
	}

	t.caught_fish_paths = {
		"sardine":  "%s/props/fish_catch_sardine.png" % base,
		"mackerel": "%s/props/fish_catch_mackerel.png" % base,
		"seabass":  "%s/props/fish_catch_seabass.png" % base,
		"snapper":  "%s/props/fish_catch_snapper.png" % base,
		"puffer":   "%s/props/fish_catch_puffer.png" % base
	}

	t.swimming_fish_paths = {
		"sardine":  "%s/props/sea_fish/swim_sardine.png" % base,
		"mackerel": "%s/props/sea_fish/swim_mackerel.png" % base,
		"seabass":  "%s/props/sea_fish/swim_seabass.png" % base,
		"snapper":  "%s/props/sea_fish/swim_snapper.png" % base,
		"puffer":   "%s/props/sea_fish/swim_puffer.png" % base,
		"angler":   "%s/props/sea_fish/swim_angler.png" % base
	}

	var icon_map := {}
	for ik in [
		"festival_pavilion", "tavern_0star", "tavern_3star", "noodle_shop",
		"flower_shop", "town_hall", "bank", "clinic",
		"rival_plot", "fish_market", "boatyard", "lookout_shrine", "fishing_spot"
	]:
		icon_map[ik] = "%s/ui/icons/icon_%s.png" % [base, ik]
	t.signboard_ui_paths = {
		"plaque_base":     "%s/ui/wood_plaque_base.png" % base,
		"direction_board": "%s/ui/wood_direction_board.png" % base,
		"key_badge":       "%s/ui/wood_key_badge.png" % base,
		"icons":           icon_map
	}

	t.seagull_sprite_paths = {
		"fly_up":    "%s/props/seagulls/seagull_fly_up.png" % base,
		"fly_glide": "%s/props/seagulls/seagull_fly_glide.png" % base,
		"fly_down":  "%s/props/seagulls/seagull_fly_down.png" % base,
		"perch":     "%s/props/seagulls/seagull_perch.png" % base
	}

	return t


func get_building_sprite_path(bldg_key: String) -> String:
	return str(building_sprite_paths.get(bldg_key, ""))


func get_prop_sprite_path(prop_key: String) -> String:
	return str(prop_sprite_paths.get(prop_key, ""))


func get_detail_sprite_path(detail_key: String) -> String:
	return str(detail_sprite_paths.get(detail_key, ""))


func get_npc_sprite_path(npc_id: String) -> String:
	return str(npc_sprite_paths.get(npc_id, ""))


func get_npc_directional_set(npc_id: String) -> Dictionary:
	return npc_directional_paths.get(npc_id, {})


func get_npc_walk_frame_paths(npc_id: String) -> Array:
	var dset: Dictionary = npc_directional_paths.get(npc_id, {})
	return dset.get("walk_down", [])


func get_shiba_directional_set() -> Dictionary:
	return shiba_directional_paths


func get_hero_fishing_paths() -> Dictionary:
	return hero_fishing_paths


func get_caught_fish_paths() -> Dictionary:
	return caught_fish_paths


func get_swimming_fish_paths() -> Dictionary:
	return swimming_fish_paths


func get_signboard_ui_paths() -> Dictionary:
	return signboard_ui_paths


func get_signboard_icon_path(icon_key: String) -> String:
	var icons: Dictionary = signboard_ui_paths.get("icons", {})
	return str(icons.get(icon_key, icons.get("town_hall", "")))


func get_seagull_sprite_paths() -> Dictionary:
	return seagull_sprite_paths


static func get_atlas_coords(tile_id: int, cx: int, cy: int, sub_x: int = 0, sub_y: int = 0, grass_variant: int = 0) -> Vector2i:
	var mx := posmod(cx, 4)
	var my := posmod(cy, 4)
	match tile_id:
		TILE_WATER:     return Vector2i(0 + mx, 0 + my)
		TILE_SAND:      return Vector2i(4 + mx, 0 + my)
		TILE_GRASS:
			if grass_variant == 1:
				return Vector2i(8 + mx, 8 + my)
			elif grass_variant == 2:
				return Vector2i(12 + mx, 8 + my)
			return Vector2i(8 + mx, 0 + my)
		TILE_ROAD:      return Vector2i(12 + mx, 0 + my)
		TILE_PIER:      return Vector2i(0 + mx, 4 + my)
		TILE_PLAZA:     return Vector2i(4 + mx, 4 + my)
		TILE_SOIL:      return Vector2i(8 + mx, 4 + my)
		TILE_CLIFF:     return Vector2i(12 + mx, 4 + clampi(sub_y, 0, 1))
		TILE_STAIRS:    return Vector2i(0 + clampi(sub_x, 0, 3), 8 + clampi(sub_y, 0, 2))
		TILE_RIVERBANK: return Vector2i(4 + mx, 8 + my)
		_:              return Vector2i(8 + mx, 0 + my)


func build_tileset(with_water_collision: bool = true) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_physics_layer(0)
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var stm := preload("res://scripts/SceneTransitionManager.gd")
	var atlas_tex: Texture2D = stm.load_tex(tileset_atlas_path)

	var source := TileSetAtlasSource.new()
	source.texture = atlas_tex
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(source, 0)

	var full_box := PackedVector2Array([
		Vector2(-32, -32), Vector2(32, -32), Vector2(32, 32), Vector2(-32, 32)
	])

	for ay in range(12):
		for ax in range(16):
			var valid := (ay < 6) or (ay < 8 and ax < 12) or (ay >= 8 and not (ay == 11 and ax < 4))
			if not valid:
				continue
			var coords := Vector2i(ax, ay)
			source.create_tile(coords)
			var is_water := (ax < 4 and ay < 4)
			var is_cliff := (ax >= 12 and ay >= 4 and ay < 6)
			if (is_water and with_water_collision) or is_cliff:
				var td := source.get_tile_data(coords, 0)
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, full_box)

	return ts

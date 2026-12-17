extends RefCounted
class_name TownTileSet

## Orthogonal 64x64 TileSet for GroundLayer (bounds) and TerrainLayer (physics collisions).
## Visual ground surfaces are rendered seamlessly via world-space repeating shaders in GroundLayer.
## Index 0: Walkable Marker (clear), Index 1: Solid Barrier (Sea/Cliff/River 64x64 collider)

const TILE_SIZE := 64


static func create_tileset() -> TileSet:
	var atlas := Image.create(2 * TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var tex := ImageTexture.create_from_image(atlas)

	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_SQUARE
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(src, 0)

	src.create_tile(Vector2i(0, 0)) # Walkable / Marker
	src.create_tile(Vector2i(1, 0)) # Solid Collider

	var half := float(TILE_SIZE) * 0.5
	var full_box := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, half), Vector2(-half, half)
	])
	var td: TileData = src.get_tile_data(Vector2i(1, 0), 0)
	if td != null:
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, full_box)

	return ts

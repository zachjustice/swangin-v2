extends RefCounted
## Bake contact shadows into one greyscale atlas with a tile per deck.
const TILE := 384
const COLUMNS := 2
const ROWS := 1
const SPAN := 10.5
const DENSITY := TILE / SPAN

var center := Vector2i.ZERO
var stamps := {}
var image := Image.create_empty(TILE * COLUMNS, TILE * ROWS, false, Image.FORMAT_RGBA8)


func _init():
	image.fill(Color.WHITE)


func select(slot: int):
	center = Vector2i(slot % COLUMNS, slot / COLUMNS) * TILE + Vector2i.ONE * (TILE / 2)


func bind(mesh: MeshInstance3D):
	var origin := Vector2(center) / Vector2(image.get_size())
	mesh.set_instance_shader_parameter("contact_origin", origin)


func shade(p: Vector3, radius: float):
	var size := maxi(1, roundi(radius * DENSITY))
	if not stamps.has(size):
		stamps[size] = _brush(size)
	var local := Vector2i((Vector2(p.x, p.z) * DENSITY).round())
	var pos := center + local - Vector2i.ONE * size
	var brush: Image = stamps[size]
	var tile := Rect2i(center - Vector2i.ONE * (TILE / 2), Vector2i.ONE * TILE)
	var overlap := tile.intersection(Rect2i(pos, brush.get_size()))
	if overlap.has_area():
		image.blend_rect(brush, Rect2i(overlap.position - pos, overlap.size), overlap.position)


func _brush(size: int) -> Image:
	var n := 2 * size + 1
	var brush := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var r := Vector2(x - size, y - size).length() / (size + .56)
			var density := .47 * (1. - smoothstep(.0, 1., r))
			brush.set_pixel(x, y, Color(.0, .0, .0, density))
	return brush


func finish() -> ImageTexture:
	image.convert(Image.FORMAT_R8)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

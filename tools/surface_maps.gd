extends SceneTree
## Bake the shared linear normal/roughness array as part of make lighting.

const SIZE := 256
# In surface.gdshaderinc order. Source, relief, mean roughness, weathering.
const LAYERS := [
	["forest/bark", 2.4, .82, .69],
	["forest/timber", 3.8, .67, 1.32],
	["forest/moss", 2.2, .85, .66],
	["gneiss", 2.6, .73, .86],
	["forest/iron", 4.6, .42, 2.31],
	["homespun", 5.4, .81, 1.73],
	["explorer/wear", 1.7, .58, .72],
	["forest/moss", 3.1, .23, .53], # Smooth the flow texture for the water surface.
]


func _initialize():
	var atlas := Image.create_empty(SIZE * 4, SIZE * 2, false, Image.FORMAT_RGB8)
	for i in LAYERS.size():
		var layer: Array = LAYERS[i]
		var photo := Image.new()
		var png := FileAccess.get_file_as_bytes("res://assets/%s.png" % layer[0])
		if photo.load_png_from_buffer(png) != OK:
			push_error("Cannot read %s" % layer[0])
			quit(1)
			return
		if i == 7:
			photo.resize(64, 64, Image.INTERPOLATE_LANCZOS)
		photo.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		var data := _bake(photo, layer[1], layer[2], layer[3])
		atlas.blit_rect(data, Rect2i(0, 0, SIZE, SIZE), Vector2i(i % 4, i >> 2) * SIZE)
	quit(atlas.save_png("res://assets/surface_maps.png"))


func _bake(photo: Image, strength: float, roughness: float, wear: float) -> Image:
	var heights := PackedFloat32Array()
	var mean := .0
	for y in SIZE:
		for x in SIZE:
			var height := photo.get_pixel(x, y).get_luminance()
			heights.append(height)
			mean += height
	mean /= heights.size()
	var data := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			# Wrapped central differences. UV.y points down the source image.
			var u := heights[y*SIZE + posmod(x-1, SIZE)] - heights[y*SIZE + (x+1) % SIZE]
			var v := heights[posmod(y-1, SIZE)*SIZE + x] - heights[((y+1) % SIZE)*SIZE + x]
			var n := Vector3(u * strength, v * strength, 1.).normalized()
			# Exposed ridges polish first. Recesses stay rough.
			var r := clampf(roughness + (mean - heights[y*SIZE + x]) * wear, .09, .98)
			data.set_pixel(x, y, Color(.5 + .5*n.x, .5 + .5*n.y, r))
	return data

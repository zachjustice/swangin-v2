extends SceneTree
## Make the visual review boards from 1280 by 720 in-engine captures.
## Run forest_review.gd -- --lineup and -- --arena, then forest_nursery.gd.

const SOURCE := "res://../build/forest/"
const TARGET := "res://../docs/review/"
const GAP := 4
const ANGLES := 3
var failed := false


func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET))
	var flags := OS.get_cmdline_user_args()
	if flags.is_empty() or "--plants" in flags:
		plants()
	if flags.is_empty() or "--trees" in flags:
		trees()
	if flags.is_empty() or "--grove" in flags:
		grove()
	if flags.is_empty() or "--platforms" in flags:
		platforms()
	quit(1 if failed else 0)


func board(width: int, height: int) -> Image:
	var result := Image.create_empty(width, height, false, Image.FORMAT_RGB8)
	result.fill(Color("d8cdbb"))
	return result


func frame(label: String) -> Image:
	var shot := Image.load_from_file(ProjectSettings.globalize_path(SOURCE + label + ".png"))
	if not shot or shot.get_size() != Vector2i(1280, 720):
		push_error("Expected a 1280×720 forest capture at " + label)
		failed = true
		return board(1280, 720)
	shot.convert(Image.FORMAT_RGB8)
	return shot


func save(image: Image, label: String):
	if failed:
		return
	var path := ProjectSettings.globalize_path(TARGET + "forest-" + label + ".jpg")
	if image.save_jpg(path, .93) != OK:
		push_error("Could not write " + path)
		failed = true
	else:
		print(path)


func plants():
	const SIZE := 340
	var output := board(SIZE * 6 + GAP * 5, SIZE * 5 + GAP * 4)
	for i in 6:
		var source := frame("nursery/plants-%d" % i)
		for j in 6 if i < 3 else 3:
			var plant := j if i < 3 else j + 6
			var middle := Vector2i(640 + (j % 3 - 1) * 399, 360 + (j / 3 * 2 - 1) * 174)
			var crop := Rect2i(middle - Vector2i.ONE * (SIZE / 2), Vector2i.ONE * SIZE)
			var column := (plant % 2) * ANGLES + i % ANGLES
			output.blit_rect(source, crop, Vector2i(column, plant / 2) * (SIZE + GAP))
	# The last tile shows the same species together in gameplay light.
	var survey := frame("arena/edge").get_region(Rect2i(0, 245, 1280, 424))
	survey.resize(SIZE * 3 + GAP * 2, SIZE, Image.INTERPOLATE_LANCZOS)
	output.blit_rect(
		survey, Rect2i(Vector2i.ZERO, survey.get_size()), Vector2i(3, 4) * (SIZE + GAP)
	)
	save(output, "plants")


func trees():
	var output := board(1920 + GAP * 2, 1720 + GAP * 3)
	var labels := [
		"elevation",
		"side",
		"aerial",
		"limb",
		"canopy",
		"trunk",
		"below",
		"branch",
		"trail",
		"arena/pin",
		"arena/edge-back",
		"arena/edge"
	]
	for i in labels.size():
		var source := frame(labels[i])
		if i < 3:
			source = source.get_region(Rect2i(280, 0, 720, 720))
		var height := 640 if i < 3 else 360
		source.resize(640, height, Image.INTERPOLATE_LANCZOS)
		var row := 0 if i < 3 else 640 + GAP + (i / 3 - 1) * (360 + GAP)
		output.blit_rect(
			source, Rect2i(Vector2i.ZERO, source.get_size()), Vector2i(i % 3 * (640 + GAP), row)
		)
	save(output, "trees")


func grove():
	const SIZE := 624
	var output := board(SIZE * 3 + GAP * 2, SIZE * 3 + GAP * 2)
	var views := ["face", "side", "top"]
	for i in 3:
		for j in views.size():
			var source := frame("specimens/oak-%02d-" % i + views[j])
			source = source.get_region(Rect2i(280, 0, 720, 720))
			source.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
			var p := Vector2i(j, i) * (SIZE + GAP)
			output.blit_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), p)
	save(output, "grove")


func platforms():
	var output := board(2880 + GAP * 2, 1620 + GAP * 2)
	var labels := [
		"start", "walk", "perch", "lookout", "cradle", "roost", "sunset", "evening", "twilight"
	]
	for i in labels.size():
		var source := frame("arena/" + labels[i])
		source.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		var xy := Vector2i((i % 3) * (960 + GAP), (i / 3) * (540 + GAP))
		output.blit_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), xy)
	save(output, "platforms")

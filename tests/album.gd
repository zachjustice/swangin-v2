extends SceneTree
## Assemble the prop turnarounds and valley views from the last GPU review.

const Props := preload("./relic_review.gd")
const SOURCE := "res://../build/gauntlet/"
const TARGET := "res://../docs/review/"
const GAP := 4
var failed := false


func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET))
	models("lookouts",Props.LOOKOUTS)
	if "--lookouts" in OS.get_cmdline_user_args():
		quit(1 if failed else 0)
		return
	models("hardware",Props.SPECS)
	models("standards",Props.Finish.MARKS)
	models("outpost",Props.POSTS)
	models("ridge",Props.RIDGE)
	var bird: Array[String] = []
	var river: Array[String] = []
	for i in 6:
		bird.append("kite/kite-%d.png"%i)
		river.append("basin%d.png"%i)
	sheet("red-kite",bird,2,Vector2i(720,406))
	sheet("basin",river,2,Vector2i(768,432))
	quit(1 if failed else 0)


func models(label: String, group: Array):
	var files: Array[String] = []
	for item in group:
		for angle in Props.VIEWS.size():
			files.append("relics/%s-%d.png"%[item[0],angle])
	sheet(label,files,Props.VIEWS.size(),Vector2i(504,504))


func sheet(label: String, files: Array[String], columns: int, tile: Vector2i):
	var rows := ceili(float(files.size())/columns)
	var stride := tile+Vector2i.ONE*GAP
	var board := Image.create_empty(stride.x*columns-GAP,stride.y*rows-GAP,false,Image.FORMAT_RGB8)
	board.fill(Color("ddd5c6"))
	for i in files.size():
		var path := ProjectSettings.globalize_path(SOURCE+files[i])
		var frame := Image.load_from_file(path)
		if not frame or frame.is_empty() or absf(Vector2(frame.get_size()).aspect()-Vector2(tile).aspect())>.01:
			push_error("Missing or invalid capture at "+path)
			failed = true
			return
		frame.convert(Image.FORMAT_RGB8)
		frame.resize(tile.x,tile.y,Image.INTERPOLATE_LANCZOS)
		var row := floori(float(i)/columns)
		board.blit_rect(frame,Rect2i(Vector2i.ZERO,tile),Vector2i(i%columns,row)*stride)
	var dest := ProjectSettings.globalize_path(TARGET+label+".jpg")
	if board.save_jpg(dest,.95)!=OK:
		push_error("Could not write "+dest)
		failed = true
	else:
		print("Saved ",label," from ",files.size()," views.")

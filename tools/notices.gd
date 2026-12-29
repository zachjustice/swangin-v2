extends SceneTree

const FONTS := {
	"Barlow Medium": "barlow-OFL.txt",
	"Barlow Condensed Semibold": "barlowcondensed-OFL.txt",
	"Lilita One": "Lilita-OFL.txt"
}


func _initialize():
	var out := ProjectSettings.globalize_path("res://../build/Notices.txt")
	var file := FileAccess.open(out,FileAccess.WRITE)
	if file==null:
		push_error("Cannot write "+out)
		quit(1)
		return
	header(file,"Canopy Adventure")
	file.store_line("Built with Godot Engine "+Engine.get_version_info()["string"]+"\n")
	file.store_line(Engine.get_license_text())
	header(file,"Violet Reach forest")
	file.store_line("Adapted from Poly Haven under CC0  https://polyhaven.com/license\n")
	file.store_line("Island Tree 01  /  Rob Tuytel and Rico Cilliers\nhttps://polyhaven.com/a/island_tree_01\n")
	file.store_line("Dead Tree Trunk 02  /  Jenelle van Heerden and Rico Cilliers\nhttps://polyhaven.com/a/dead_tree_trunk_02\n")
	file.store_line("Tree Small 02  /  Rico Cilliers\nhttps://polyhaven.com/a/tree_small_02\n")
	file.store_line("Dry Branches Medium 01  /  Rico Cilliers\nhttps://polyhaven.com/a/dry_branches_medium_01\n")
	file.store_line("Bark Brown 02  /  Rob Tuytel\nhttps://polyhaven.com/a/bark_brown_02")
	for label in FONTS:
		header(file,label)
		var license := FileAccess.get_file_as_string("res://assets/fonts/"+FONTS[label])
		if license.is_empty():
			push_error("Missing notice for "+label)
			quit(1)
			return
		file.store_line(license)
	header(file,"Godot Engine third-party components")
	for item in Engine.get_copyright_info():
		file.store_line(item["name"])
		for part in item["parts"]:
			for line in part.get("files",[]):
				file.store_line("    "+line)
			for line in part.get("copyright",[]):
				file.store_line("    "+line)
			file.store_line("    "+part["license"])
		file.store_line("")
	var info := Engine.get_license_info()
	var names := info.keys()
	names.sort()
	for key in names:
		header(file,key)
		file.store_line(info[key])
	file.close()
	print("Wrote ",out)
	quit()


func header(file: FileAccess,label: String):
	file.store_line("\n"+label)
	file.store_line("=".repeat(label.length())+"\n")

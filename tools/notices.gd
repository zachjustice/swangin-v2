extends SceneTree
## Collect notices from the installed engine and bundled fonts without the editor cache.

const FONTS := {
	"Barlow Medium": "barlow-OFL.txt",
	"Barlow Condensed Semibold": "barlowcondensed-OFL.txt",
	"Cinzel": "cinzel-OFL.txt",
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

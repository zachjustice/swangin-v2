extends RefCounted


static func folder(relative: String, fallback := "") -> String:
	var root := OS.get_environment("REVIEW_DIR")
	if root.is_empty():
		root = ProjectSettings.globalize_path("res://../build")
		if fallback:
			relative = fallback
	return root.path_join(relative)

extends ShaderMaterial

const MARKS := [
	["compass","d65732"],
	["pine","246271"],
	["peaks","ecab36"],
	["falcon","b44043"],
]


static func paint(flag: MeshInstance3D, id: int):
	var color := Color(MARKS[id][1])
	flag.set_instance_shader_parameter("dye",Vector3(color.r,color.g,color.b))
	flag.set_instance_shader_parameter("crest",float(id+1))


func _init():
	shader = preload("res://shaders/outpost.gdshader")
	set_shader_parameter("standards",preload("res://assets/standards.svg"))

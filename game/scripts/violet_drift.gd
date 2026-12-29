extends RefCounted

const Dawn := preload("res://scripts/violet_dawn.gd")


static func build(parent: Node3D):
	var rng := RandomNumberGenerator.new()
	rng.seed = 48533
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = 568
	for i in batch.instance_count:
		var at: Vector3
		if i<148:
			at = Dawn.POOL+Dawn.AXIS*rng.randf_range(-9.,38.)
			at += Vector3(rng.randfn(.0,3.6),rng.randfn(.0,2.),rng.randfn(.0,3.6))
		else:
			at = Vector3(rng.randf_range(-36.,36.),rng.randf_range(-11.,23.),rng.randf_range(-59.,59.))
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/violet_motes.gdshader")
	material.set_shader_parameter("shade_map",preload("res://assets/forest/cluster.png"))
	var layer := MultiMeshInstance3D.new()
	layer.name = "Pollen"
	layer.multimesh = batch
	layer.material_override = material
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.extra_cull_margin = 4.
	parent.add_child(layer)

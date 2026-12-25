extends SceneTree
## Development entry point for the same benchmark available in an export.

const Benchmark := preload("res://scripts/benchmark.gd")


func _initialize():
	boot.call_deferred()


func boot():
	seed(8219)
	var world := load("res://scenes/main.tscn").instantiate() as Node
	root.add_child(world)
	current_scene = world
	world.add_child(Benchmark.new())

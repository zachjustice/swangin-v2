extends Node

var sample: Callable


func _init(observer: Callable):
	process_physics_priority = 15
	sample = observer


func _physics_process(_dt: float):
	sample.call(false)


func _process(_dt: float):
	sample.call(true)

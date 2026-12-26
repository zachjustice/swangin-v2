extends Node
## Attach after the rig to read each joint pose once the solver finishes
## and again after interpolation. The next physics_frame can see the last draw.

var sample: Callable


func _init(observer: Callable):
	sample = observer


func _physics_process(_dt: float):
	sample.call(false)


func _process(_dt: float):
	sample.call(true)

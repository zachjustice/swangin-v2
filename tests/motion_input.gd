extends "./motion_lab.gd"
## Simulate discovery at startup and a hotplug during the recorded walk.


func _start():
	world.controller._connection(0,true)
	world.controller._connection(1,true)
	await super()


func _drive():
	if drill=="footwork" and tick==12:
		var held := world.controller.move
		_expect(held.x>.0,"startup pads blocked the virtual stick")
		Input.joy_connection_changed.emit(2,true)
		_expect(world.controller.move==held,"hotplug interrupted the recorded walk")
	super()

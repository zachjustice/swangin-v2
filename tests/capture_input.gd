extends Node
## Keep desktop input from moving the pointer, choosing a ranger or starting
## a round while a test window is drawing. Playback uses device -7.

func _init():
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent):
	if event.device!=-7:
		get_viewport().set_input_as_handled()

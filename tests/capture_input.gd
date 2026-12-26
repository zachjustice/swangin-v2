extends Node
## Keep desktop input from moving the pointer, choosing a ranger or starting
## a round while a test window is drawing. Playback uses device -7.

func _init():
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready():
	set_process(not Engine.get_write_movie_path().is_empty() and DisplayServer.get_name()!="headless")


func _process(_dt: float):
	# On macOS a covered movie window skips presentation. Draw after the
	# camera and HUD update, including the title and setup between drills.
	if not DisplayServer.window_can_draw():
		RenderingServer.force_draw.call_deferred(false)


func _input(event: InputEvent):
	if event.device!=-7:
		get_viewport().set_input_as_handled()

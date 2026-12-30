extends Node

var pad_device := -7

func _init():
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready():
	set_process(not Engine.get_write_movie_path().is_empty() and DisplayServer.get_name()!="headless")


func _process(_dt: float):
	if not DisplayServer.window_can_draw():
		RenderingServer.force_draw.call_deferred(false)


func _input(event: InputEvent):
	if event.device!=-7 and event.device!=pad_device:
		get_viewport().set_input_as_handled()

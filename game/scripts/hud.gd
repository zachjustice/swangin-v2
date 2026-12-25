extends Control

signal exit_requested
signal canopy_requested

const INK := Color("#172342")
const PAPER := Color("#fff8e8")
const YELLOW := Color("#ffca39")
const AQUA := Color("#45f3d2")
const SHADOW := Color(0.04, 0.07, 0.16, 0.33)
const TYPE := preload("res://assets/fonts/LilitaOne-Regular.ttf")
var session
var paused := false
var message := ""
var remaining := 0.0
var age := 0.0
var impact := 0.0
var muted := false


func show_notice(words: String):
	message = words
	remaining = 1.55


func _process(dt):
	if not paused:
		age += dt
		remaining = maxf(0, remaining - dt)
		impact = maxf(0, impact - dt * 4)
	queue_redraw()


func label(at: Vector2, words: String, px: int, color := PAPER, border := 0, center := false):
	if center:
		at.x -= TYPE.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	if border > 0:
		draw_string_outline(
			TYPE, at + Vector2(0, 2), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, border + 1, INK
		)
		draw_string_outline(TYPE, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, border, INK)
	draw_string(TYPE, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func pill(at: Vector2, length: float, height: float, color: Color):
	var points := PackedVector2Array()
	for end in 2:
		var center := at + Vector2(length - height / 2 if end == 0 else height / 2, 0)
		for i in 21:
			points.append(center + Vector2.from_angle((end - 0.5 + i / 20.0) * PI) * height / 2)
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, color, 1, true)


func _draw():
	if session == null:
		return
	var a = session.player
	var c := size * 0.5
	var bottom := size.y - 43
	var right := size.x - 29
	var speed: float = a.velocity.length()
	# Two-color printed wordmark with a dropped outline.
	draw_set_transform(Vector2(29, 54), -0.056)
	label(Vector2.ZERO, "SWANGIN", 37, PAPER, 5)
	label(Vector2(TYPE.get_string_size("SWANGIN", 0, -1, 37).x + 4, 0), "V2", 26, YELLOW, 4)
	draw_set_transform(Vector2.ZERO)
	pill(Vector2(right - 130, 52), 130, 49, SHADOW)
	pill(Vector2(right - 130, 48), 130, 49, INK)
	var skull := Vector2(right - 103, 46)
	draw_circle(skull, 14, PAPER, true, -1, true)
	draw_rect(Rect2(skull + Vector2(-9, 7), Vector2(18, 10)), PAPER)
	for side in [-1, 1]:
		draw_circle(skull + Vector2(side * 5, 1), 3.6, INK, true, -1, true)
		draw_line(skull + Vector2(side * 3, 13), skull + Vector2(side * 3, 18), INK, 2)
	label(Vector2(right - 81, 56), "KOs", 20, YELLOW)
	label(Vector2(right - 27, 59), str(session.kills), 32, PAPER, 0, true)
	# Segments become gold at the lethal speed threshold.
	pill(Vector2(26, bottom + 4), 198, 55, SHADOW)
	pill(Vector2(26, bottom), 198, 55, INK)
	label(Vector2(43, bottom + 11), "%02d" % roundi(speed), 32, YELLOW if speed >= 10 else PAPER)
	label(Vector2(87, bottom + 9), "m/s", 17, PAPER)
	for j in 10:
		var fill := Color("#415272")
		if speed > j * 2:
			fill = YELLOW if speed >= 10 else AQUA
		var p := Vector2(124 + 8 * j, bottom + 9)
		draw_line(p, p + Vector2(4, -14 - j), fill, 5, true)
	var ready: bool = a.dash_cooldown <= 0
	pill(Vector2(right - 183, bottom + 4), 183, 50, SHADOW)
	pill(Vector2(right - 183, bottom), 183, 50, INK)
	for j in 2:
		var p := Vector2(right - 165 + 11 * j, bottom)
		draw_polyline(
			[p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8)],
			AQUA if ready else Color("#677492"),
			5,
			true
		)
	label(Vector2(right - 125, bottom + 7), "DASH", 20)
	label(
		Vector2(right - 42, bottom + 7),
		"SHIFT" if ready else "%.1f" % a.dash_cooldown,
		19,
		AQUA if ready else PAPER,
		0,
		true
	)
	if not ready:
		draw_line(
			Vector2(right - 153, bottom + 16),
			Vector2(right - 153 + 123 * (1 - a.dash_cooldown / 0.85), bottom + 16),
			AQUA,
			3,
			true
		)
	if not a.dead and not paused:
		var locked: bool = session.can_grapple or a.hooked
		var r := 12.0 if locked else 8.0
		for i in 4:
			var start := i * PI / 2 + 0.24
			var end := start + 1.08
			draw_arc(c, r, start, end, 12, INK, 5, true)
			draw_arc(
				c, r, start, end, 12, YELLOW if a.hooked else (AQUA if locked else PAPER), 2.6, true
			)
		draw_circle(c, 3, INK, true, -1, true)
		draw_circle(c, 1.7, PAPER, true, -1, true)
		if a.hooked:
			label(c + Vector2(0, -24), "%d m" % roundi(a.rope_length), 18, YELLOW, 3, true)
		elif age < 7 and locked:
			label(c + Vector2(0, -24), "HOLD LMB", 16, PAPER, 3, true)
	elif not paused:
		label(c + Vector2(0, 37), "RESPAWN  %.1f" % maxf(0, a.death_left), 25, PAPER, 4, true)
	if impact > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.23, 0.18, impact * 0.15))
	if remaining > 0 and not paused:
		label(Vector2(c.x, 97 - 14 * maxf(0, 1 - remaining * 4)), message, 31, YELLOW, 5, true)
	if age < 10 and not paused:
		label(Vector2(c.x, bottom + 5), "ESC   CONTROLS     •     F6   CANOPY", 16, PAPER, 3, true)
	if paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.053, 0.135, 0.82))
		draw_set_transform(c)
		label(Vector2(0, -181), "PAUSED", 59, YELLOW, 6, true)
		var y := -123
		for row in [
			["W A S D", "Move & steer"],
			["SPACE", "Jump"],
			["SHIFT", "Dash with WASD or forward"],
			["MOUSE", "Aim"],
			["HOLD LMB", "Grapple"],
			["Q / E   •   WHEEL", "Reel in / out"],
			["R", "Respawn"],
			["M", "Sound off" if muted else "Sound on"]
		]:
			label(Vector2(-210, y), row[0], 21, AQUA)
			label(Vector2(-10, y), row[1], 21)
			y += 34
		label(
			Vector2(0, 177), "Hit a slower rival at 10 m/s or more to score.", 21, YELLOW, 0, true
		)
		label(Vector2(0, 205), "Hook the orb to change the sky.", 19, PAPER, 0, true)
		label(Vector2(0, 256), "ESC   RESUME      •      F6   CANOPY      •      X   QUIT", 20, PAPER, 3, true)
		draw_set_transform(Vector2.ZERO)


func _input(event):
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			set_paused(not paused)
		KEY_M:
			muted = not muted
			AudioServer.set_bus_mute(0, muted)
		KEY_F6:
			canopy_requested.emit()
		KEY_X:
			if paused:
				exit_requested.emit()


func set_paused(value: bool):
	paused = value
	if not paused:
		session.resume_inputs()
	get_tree().paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED

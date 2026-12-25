extends RefCounted
## Portrait gaze shifts first. The head follows as the eyes settle.

var clock := 0.
var head := Vector3.ZERO
var gaze := Vector2.ZERO
var brow := .0
var brow_height := .0
var brow_tilt := .0
var lids := .0
var warmth := .0
var reach := .0
var breath := .0
var exhale := .0


# Sync the blink to the gaze shift. Close fast, hold 2–3 frames, then open slowly.
func _blink(time: float) -> float:
	return smoothstep(-.082,-.014,time)-smoothstep(.024,.154,time)


func advance(dt: float):
	clock = fposmod(clock+dt,11.6)
	# Scan grove, horizon and lens, then glance up at the canopy.
	var glance := smoothstep(.77,.87,clock)-smoothstep(2.48,2.59,clock)
	var scan := smoothstep(.91,1.42,clock)-smoothstep(2.62,3.25,clock)
	var near := smoothstep(2.63,3.36,clock)-smoothstep(5.04,6.02,clock)
	var up := smoothstep(6.49,6.58,clock)-smoothstep(7.83,7.92,clock)
	var canopy := smoothstep(6.64,7.17,clock)-smoothstep(7.98,8.8,clock)
	var rest := smoothstep(8.0,8.9,clock)-smoothstep(9.91,11.45,clock)

	head.y = -.235-.207*scan+.118*near-.087*canopy+.061*rest
	head.x = -.027+.102*scan-.024*near+.142*canopy
	head.z = -.039+.067*scan+.043*near-.03*canopy
	gaze.x = -.16+.67*glance-.32*scan+.035*near+.202*up-.07*canopy
	gaze.y = .18+.266*glance-.235*scan+.66*up-.472*canopy
	# Find a second point on the horizon, then return to the lens.
	var refocus := smoothstep(1.78,1.84,clock)-smoothstep(2.46,2.55,clock)
	gaze += Vector2(.103,.087)*refocus
	gaze += Vector2(-.121,-.097)*(smoothstep(4.27,4.34,clock)-smoothstep(5.19,5.31,clock))
	brow = smoothstep(.86,1.11,clock)-smoothstep(1.62,2.48,clock)
	brow += .6*(smoothstep(6.69,7.03,clock)-smoothstep(7.29,8.04,clock))
	var squint := smoothstep(1.29,1.75,clock)-smoothstep(1.98,2.34,clock)
	brow_height = .0005+.0011*near-.0014*squint
	brow_tilt = -.042+.037*squint-.038*near
	var blink := _blink(clock-2.58)+_blink(1.17*(clock-5.25))+_blink(clock-8.04)
	lids = lerpf(.046+.135*squint-.037*near-.011*canopy,1.,blink)
	warmth = .14+.48*near+.25*rest-.07*squint


## Salute on the inhale. Let the shoulder and elbow settle before returning the fist to the belt.
func win(t: float, identity: StringName):
	var notice := smoothstep(.23,.36,t)-smoothstep(.95,1.12,t)
	var raise := smoothstep(.36,.73,t)-smoothstep(1.13,1.59,t)
	var nod := smoothstep(1.13,1.49,t)-smoothstep(1.52,2.21,t)
	var ease := smoothstep(1.39,2.44,t)
	var squint := smoothstep(.42,.96,t)-smoothstep(1.67,2.63,t)
	var blink := _blink((t-1.31)*.87)
	var relief := smoothstep(.20,.78,t)-.63*ease
	warmth = .21+.65*relief
	brow = .77*raise+.41*nod
	brow_height = .0
	brow_tilt = .0
	lids = .072+.084*squint
	head.x = -.037+.104*raise-.168*nod-.031*ease
	head.y = -.146-.190*raise+.089*nod-.083*ease
	head.z = -.043-.094*raise-.116*nod+.061*ease
	gaze.x = -.138+.583*notice-.19*raise-.036*ease
	gaze.y = .178+.622*notice-.137*raise+.166*nod
	reach = smoothstep(.38,.66,t)-.77*smoothstep(.94,1.36,t)
	reach += .116*(smoothstep(1.35,1.62,t)-smoothstep(1.66,2.01,t))
	reach -= .23*smoothstep(1.8,2.25,t)
	breath = smoothstep(.11,.65,t)-smoothstep(1.03,1.85,t)
	exhale = smoothstep(1.08,1.57,t)-smoothstep(1.64,2.26,t)
	# As cheers fade, look at a rival. Let chin and shoulders follow at different speeds.
	var time := fposmod(maxf(.0,t-2.15),8.85)
	var find := smoothstep(.64,.72,time)-smoothstep(2.72,2.84,time)
	var turn := smoothstep(.79,1.34,time)-smoothstep(2.93,3.72,time)
	var glance := find-.30*turn
	blink += _blink(time-2.81)+_blink(1.16*(time-6.53))
	match identity:
		&"Mint": # Bram raises his chin, keeping a steady gaze.
			head += Vector3(.086,-.089,-.026)*turn
			gaze += Vector2(.32,.421)*glance
			brow *= .61
			warmth *= .73
		&"Sunny": # Ash lets his brow soften in recognition.
			head += Vector3(.043,-.021,-.071)*turn
			gaze += Vector2(.617,.431)*glance
			brow += .48*turn
			brow_height = .00184*turn
			brow_tilt = -.086*turn
			warmth += .371*turn
			lids -= .039*turn
		&"Plum": # Iris checks over one shoulder with a raised brow.
			head += Vector3(.068,.209,.115)*turn
			gaze += Vector2(-.907,.429)*glance
			brow += .83*turn
			brow_height = -.0027
			brow_tilt = .048
			warmth += .182*turn
		_: # The ranger lets out a breath and looks across the grove.
			head += Vector3(.039,-.177,-.064)*turn
			gaze += Vector2(.607,.255)*glance
			brow += .41*turn
			brow_height = -.0028
			brow_tilt = .052
			warmth += .11*turn
	lids = lerpf(lids+.063*turn,1.,blink)

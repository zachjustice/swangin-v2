extends RefCounted
## Branching plans in arena metres. The two porches come first, followed by the
## fork, its eastern spur and two low footholds. The middle oak owns both spurs.
enum Site { WEST, EAST, FORK }

const ROOT_DROP := 180.
const TRUNKS := [Vector3(-10.2,0,27), Vector3(-9,0,-27), Vector3(-18,0,-.5)]
const STATIONS := [
	Vector3(0,0,24), Vector3(-2,0,-24),
	Vector3(0,4,0), Vector3(7,5,-6),
	Vector3(2,-4,16), Vector3(0,-4,-16)
]

# Stem centres and radii. The crown leans away from the sunlit route.
const STEMS := [
	[
		Vector4(-18,-72,39,10.6), Vector4(-12,-34,39,8.6), Vector4(-10,-17,32,6.3),
		Vector4(-10,-7,28,5), Vector4(-10.2,0,27,4.1), Vector4(-9.71,7.3,25,3.81),
		Vector4(-9,13,26,3.2), Vector4(-10,19,28,2.81), Vector4(-7,24,31,2.21),
		Vector4(-5,29,29,1.33), Vector4(-6,33,28,.13)
	], [
		Vector4(-24,-73,-44,11.3), Vector4(-18,-33,-35,9.1), Vector4(-11,-18,-33,6.9),
		Vector4(-8,-7.2,-30,5.12), Vector4(-9,0,-27,4.3), Vector4(-10,6,-26,3.8),
		Vector4(-9,13,-25,3.5), Vector4(-8,20,-28,3), Vector4(-12,25,-28,2.34),
		Vector4(-14,32,-26,1.8), Vector4(-13,36,-23,.11)
	], [
		Vector4(-29,-77,-9,12), Vector4(-27,-37,-2,9.6), Vector4(-24,-21,2,8.1),
		Vector4(-20,-8,1,6.3), Vector4(-18,0,-.5,5.3), Vector4(-19,8,-2,4.9),
		Vector4(-20,14,1,4.2), Vector4(-18,20,2,3.6), Vector4(-17,28,-1,2.9),
		Vector4(-13.5,36,-4,1.67), Vector4(-11,41,-4,.08)
	]
]

# Each bough is a row of (x, moss height, z, half-width) followed by the
# indices of the knots that make good catches on the underside. Position
# grips directly on the swept hull so moving a limb also moves its targets.
const LIMBS := [
	[
		[[
			Vector4(-8,10,25,3.31), Vector4(-7.7,13.6,21.3,2.75),
			Vector4(-9,16,17,2.19), Vector4(-7,16.5,12,1.83),
			Vector4(-6.51,15.21,8.5,1.03), Vector4(-7.45,16,6.42,.08)
		], [2,3,4]],
		[[
			Vector4(-7.31,15,12.43,1.54), Vector4(-4.65,14.9,11.34,1.34),
			Vector4(0,14,10,1.21), Vector4(3.1,14.64,9.54,.69), Vector4(4.41,15.73,8.4,.08)
		], [2,3]],
		[[
			Vector4(-7.5,6.34,26,2.48), Vector4(-2.2,10.3,29.5,2.11),
			Vector4(4.41,11.4,26.3,1.64), Vector4(6.96,11.2,20.3,1.38),
			Vector4(7.6,10.67,16.77,.84), Vector4(10,11.61,15.7,.1)
		], [2,3,4]],
		[[
			Vector4(-8.3,-5.72,27,3.3), Vector4(-4.18,-4.73,24.5,2.67),
			Vector4(-.16,-4.64,22.12,2.25), Vector4(1.48,-4.37,19.2,1.98),
			Vector4(2,-4,16,1.88), Vector4(3.54,-3.86,14.11,.91),
			Vector4(4.6,-3.27,13.57,.1)
		], [3,4]],
		[[
			Vector4(-9,19,27,2.87), Vector4(-11,21,22,2.12),
			Vector4(-13.34,22.6,19,1.8), Vector4(-13,23.1,15,1.03),
			Vector4(-15,25.3,12.7,.09)
		], [2,3]]
	], [
		[[
			Vector4(-10,10,-26,3.31), Vector4(-12,13.9,-22.2,2.84),
			Vector4(-12.25,15.8,-19.1,2.35), Vector4(-10,16.31,-16,1.81),
			Vector4(-11,15.91,-12,1.08), Vector4(-10.2,17.12,-10,.08)
		], [2,3,4]],
		[[
			Vector4(-10.7,15.6,-18,1.81), Vector4(-6.8,16.34,-15.7,1.53),
			Vector4(-3.2,16.2,-13,1.31), Vector4(.18,15.5,-11.2,1.1),
			Vector4(2.83,15.9,-8.93,.53), Vector4(3.54,16.6,-7.5,.08)
		], [1,3,4]],
		[[
			Vector4(-9,5,-27,2.72), Vector4(-3,11.5,-24.7,2.05),
			Vector4(2,13.8,-20.2,1.82), Vector4(6,13.5,-19.34,1.57),
			Vector4(8.5,11.82,-15,1.24), Vector4(8.65,11.14,-12.3,.86),
			Vector4(10.4,12.6,-11.74,.09)
		], [2,4,5]],
		[[
			Vector4(-8,-5.6,-30,3.1), Vector4(-4.81,-3,-25,2.73),
			Vector4(-1.12,-4.78,-21.1,2.08), Vector4(-.6,-4.47,-18.46,2.05),
			Vector4(0,-4,-16,1.83), Vector4(.4,-3.4,-12.61,1.16),
			Vector4(-.13,-2.66,-11,.12)
		], [3,4]],
		# Catch long flights beyond the bell without drawing a quick cast
		# away from the high limbs. Leave room to jump back to the porch.
		[[
			Vector4(-9,-1.32,-28.2,3.13), Vector4(-6.4,.21,-31.07,2.8),
			Vector4(-3.21,1.06,-31.85,2.53), Vector4(-.32,1.56,-31.49,2.58),
			Vector4(2.74,1.48,-31.21,2.08), Vector4(5.8,1.72,-32.71,1.3),
			Vector4(7.31,2.99,-34.14,.09)
		], []]
	], [
		[[
			Vector4(-18,1.89,-1,4.13), Vector4(-13,3.81,-2.1,3.51),
			Vector4(-9.23,4.71,-4.27,2.81), Vector4(-6.4,4.81,-4.24,2.63),
			Vector4(-3.1,4.52,-2.15,2.54), Vector4(0,4,0,2.87),
			Vector4(2.84,4.09,1.65,2.58), Vector4(4.92,4.31,5.41,2.11),
			Vector4(7.31,3.95,8.34,1.22), Vector4(9.19,4.46,9.01,.35),
			Vector4(10.23,5.13,8.91,.07)
		], [2,4,5,7]],
		[[
			Vector4(.64,3.9,.52,2.27), Vector4(3.62,4.33,-.9,2.21),
			Vector4(5.22,4.71,-3.78,2.03), Vector4(7,5,-6,1.91),
			Vector4(8.68,5.75,-6.31,1.14), Vector4(10.78,6.5,-5.51,.09)
		], [2,3]],
		[[
			Vector4(-19,16,1,3.8), Vector4(-13.46,18.64,3.71,2.91),
			Vector4(-8,20.65,4,2.51), Vector4(-4.2,20.5,1.65,1.93),
			Vector4(.22,20.23,.24,1.61), Vector4(5.61,20.89,1.61,1.24),
			Vector4(9.43,21.6,.38,.79), Vector4(11,22.72,-1.32,.07)
		], [2,4,5,6]],
		[[
			Vector4(-20,9,-2,3.39), Vector4(-16,12,-5,2.64),
			Vector4(-15,13.36,-10,1.99), Vector4(-16.8,12.9,-13,.94),
			Vector4(-16,13.62,-15,.12)
		], [2,3]],
		[[
			Vector4(-19,7,-.5,3.11), Vector4(-17,8,4.76,2.36),
			Vector4(-14.7,9.3,8.8,2.06), Vector4(-14.2,10.2,12.11,1.21),
			Vector4(-13.2,11.3,14.1,.11)
		], [2,3]]
	]
]

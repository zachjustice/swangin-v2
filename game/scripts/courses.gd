extends RefCounted

const SUNREACH := [
	Vector3(0,8,22), Vector3(0,7,9), Vector3(0,6,-2), Vector3(0,4,-20),
	Vector3(0,5,-34), Vector3(-11,6,-38), Vector3(-28,2,-45), Vector3(-51,-3,-49),
	Vector3(-74,-1,-47), Vector3(-97,-6,-35), Vector3(-109,-2,-12), Vector3(-104,4,8),
	Vector3(-90,8,15), Vector3(-73,-4,25), Vector3(-47,-7,36), Vector3(-22,-6,46),
	Vector3(2,0,55), Vector3(13,6,58), Vector3(6,10,46), Vector3(0,6,36),
	Vector3(-10,6,15), Vector3(-12,14,-6), Vector3(-10,9,-20), Vector3(-20,11,-34),
	Vector3(-26,31,-45), Vector3(-34,49,-32), Vector3(-45,25,-38), Vector3(-73,25,-31),
	Vector3(-94,10,-17), Vector3(-90,17,1), Vector3(-78,9,-9), Vector3(-67,13,-22),
	Vector3(-52,13,-12), Vector3(-54,17,4), Vector3(-47,39,16), Vector3(-38,42,30),
	Vector3(-24,44,43), Vector3(-4,52,45), Vector3(-16,47,35), Vector3(-41,48,13),
	Vector3(-28,47,1), Vector3(-51,52,12), Vector3(-21,25,35), Vector3(-2,31,58),
	Vector3(9,45,67), Vector3(4,33,57), Vector3(-12,20,36), Vector3(-18,9,21),
	Vector3(-3,-2,-5), Vector3(10,7,-22), Vector3(3,-1,-50),
	Vector3(-2,-1,-78), Vector3(-24,7,-81), Vector3(-34,13,-71), Vector3(-45,10,-53),
	Vector3(-54,7,-41), Vector3(-70,30,-22), Vector3(-71,28,-8), Vector3(-66,23,14),
	Vector3(-62,18,29), Vector3(-58,17,44), Vector3(-59,36,53), Vector3(-69,9,59),
	Vector3(-46,0,71), Vector3(-31,-9,71), Vector3(-13,-10,64), Vector3(3,-1,57),
	Vector3(16,-1,41), Vector3(19,-11,16), Vector3(27,10,-3), Vector3(27,34,-3),
	Vector3(32,39,-19), Vector3(19,28,-13), Vector3(-5,11,-8),
]
const CANYON := [
	Vector3(0,17,65), Vector3(0,19,52), Vector3(0,14,38), Vector3(0,9,19),
	Vector3(0,8,-6), Vector3(0,7,-30), Vector3(0,15,-50), Vector3(0,17,-68),
	Vector3(0,13,-81), Vector3(13,8,-66), Vector3(27,11,-62), Vector3(47,8,-73),
	Vector3(60,14,-69), Vector3(61,2,-61), Vector3(69,2,-38), Vector3(73,3,-26),
	Vector3(82,4,-19), Vector3(92,2,-9), Vector3(99,2,1), Vector3(91,2,12),
	Vector3(71,4,31), Vector3(68,2,40), Vector3(62,3,57), Vector3(79,2,57),
	Vector3(75,21,43), Vector3(69,46,20), Vector3(72,38,12), Vector3(90,40,-4),
	Vector3(88,49,-24), Vector3(77,48,-31), Vector3(58,39,-23), Vector3(61,58,-13),
	Vector3(67,54,-4), Vector3(54,35,14), Vector3(50,16,24), Vector3(38,13,32),
	Vector3(21,30,46), Vector3(26,18,58), Vector3(50,2,73), Vector3(29,2,74),
	Vector3(7,4,64), Vector3(0,2,54), Vector3(0,2,40), Vector3(-9.5,5,18),
	Vector3(-1,23,10), Vector3(0,25,-8), Vector3(-4,34,-24), Vector3(-8,16,-42),
	Vector3(-33,18,23), Vector3(-48,24,31), Vector3(-58,28,32), Vector3(-59,42,32),
	Vector3(-72,54,31), Vector3(-90,39,29), Vector3(-100,24,28), Vector3(-61,34,22),
	Vector3(-49,25,53), Vector3(-39,34,78), Vector3(-26,22,82),
]


static func points(arena) -> PackedVector3Array:
	return PackedVector3Array(SUNREACH if arena.solo else CANYON)

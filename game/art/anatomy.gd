## Articulated first-person models. The palms face -Z.
extends RefCounted

const MeshBuilder = preload("res://art/mesh_builder.gd")
const UP = Vector3.UP
const SKIN = Color("ad5935")
const SUN = Color("c77548")
const NAIL = Color("e6996b")
const SHIRT = Color("0b7778")
const CLOTH = Color("fff0ca")
const GOLD = Color("f2b435")

static func hand(side: float, closed: bool) -> ArrayMesh:
	var m := MeshBuilder.new()
	m.oval(Vector3(0,0.049,0),Vector3(0.059,0.077,0.033),SKIN,11,7)
	# Knuckles, finger pads and nails are built along individual joints.
	for j in 4:
		var x: float = side*(j-1.5)*0.027
		var base := Vector3(x,0.084-0.005*absf(j-1),0.004)
		var length_scale: float = [0.96,1.0,0.94,0.79][j]
		var a := base + Vector3(x*0.23,0.047,0.0)*length_scale
		var b := a + Vector3(x*0.065,0.032,-0.012)*length_scale
		var c := b + Vector3(x*0.014,0.023,-0.016)*length_scale
		if closed:
			base = Vector3(side*0.02,0.091-j*0.026,0.008)
			a = base + Vector3(-side*0.047,0,0.014)
			b = a + Vector3(-side*0.028,0,-0.023)
			c = b + Vector3(side*0.01,0,-0.034)
		m.rod(base,a,0.016,SKIN,0.014)
		m.oval(a,Vector3.ONE*0.0146,SUN)
		m.rod(a,b,0.014,SKIN,0.012)
		m.oval(b,Vector3.ONE*0.0125,SKIN)
		m.rod(b,c,0.012,SKIN,0.0103)
		m.oval(c,Vector3.ONE*0.0107,SKIN)
		if not closed:
			m.oval(c+Vector3(0,-0.001,0.009),Vector3(0.0072,0.009,0.003),NAIL,7,4)
	var root := Vector3(-side*0.037,0.028,0)
	var joint := root + Vector3(-side*0.036,0.024,-0.014)
	var tip := joint + Vector3(-side*0.026,0.036,-0.014)
	if closed:
		root = Vector3(side*0.03,0.042,0)
		joint = Vector3(side*0.023,0.104,0.01)
		tip = Vector3(-side*0.023,0.112,0.023)
	m.rod(root,joint,0.023,SKIN,0.016)
	m.oval(joint,Vector3.ONE*0.017,SUN)
	m.rod(joint,tip,0.016,SKIN,0.013)
	m.oval(tip,Vector3.ONE*0.013,SKIN)
	m.oval(tip+Vector3(0,0,0.011),Vector3(0.009,0.011,0.003),NAIL)
	return m.bake()

static func cupped_hand() -> ArrayMesh:
	var m := MeshBuilder.new()
	m.oval(Vector3(0.018,0.016,0.042),Vector3(0.071,0.033,0.073),SKIN,11,6)
	for j in 4:
		var x := (j-1.5)*0.028
		var a := Vector3(x+0.021,0.021,0.073)
		var b := a+Vector3(x*0.2,0.025,0.05)
		var c := b+Vector3(0,0.044,0.041)
		var d := c+Vector3(0,0.029-j*0.002,0.005)
		m.rod(a,b,0.017,SKIN,0.015)
		m.oval(b,Vector3.ONE*0.016,SUN)
		m.rod(b,c,0.015,SKIN,0.013)
		m.oval(c,Vector3.ONE*0.013,SKIN)
		m.rod(c,d,0.013,SKIN,0.012)
		m.oval(d,Vector3.ONE*0.012,SKIN)
		m.oval(d+Vector3(0,-0.004,0.009),Vector3(0.007,0.010,0.004),NAIL)
	m.rod(Vector3(0.052,0.014,0.013),Vector3(0.131,0.041,0.057),0.025,SKIN,0.019)
	m.rod(Vector3(0.131,0.041,0.057),Vector3(0.159,0.092,0.082),0.019,SKIN,0.015)
	m.oval(Vector3(0.159,0.092,0.082),Vector3.ONE*0.016,SUN)
	return m.bake()

static func arm_piece(lower: bool, side: float, shirt:=SHIRT, accent:=GOLD) -> ArrayMesh:
	# The parent stretches local Y to reach between two joints.
	var m := MeshBuilder.new()
	if lower:
		m.rod(Vector3.ZERO,UP*0.31,0.048,SKIN,0.056,12)
		m.rod(UP*0.31,UP,0.056,SKIN,0.032,12)
		m.oval(Vector3.ZERO,Vector3(0.052,0.153,0.052),SKIN,11,6)
		m.oval(UP*0.98,Vector3(0.034,0.103,0.034),SKIN)
		if side>0:
			for j in 4:
				var p := UP*(0.803+j*0.027)
				m.rod(p,p+UP*0.027,0.041-j*0.0005,accent if j==1 else shirt.darkened(0.16),-1,12)
		else:
			m.rod(UP*0.71,UP*0.833,0.044,Color("232e32"),0.042,12)
			m.rod(UP*0.737,UP*0.765,0.045,accent,-1,16)
	else:
		var rows: Array[PackedVector3Array] = []
		var colours: Array[PackedColorArray] = []
		for p in [Vector2(-0.242,0.004),Vector2(-0.225,0.033),Vector2(-0.16,0.064),Vector2(-0.06,0.082),
				Vector2(0.078,0.086),Vector2(0.39,0.081),Vector2(0.76,0.072)]:
			var row := PackedVector3Array()
			var shade := PackedColorArray()
			for j in 22:
				var t := TAU*j/22
				row.append(Vector3(p.y*sin(t),p.x,p.y*cos(t)))
				shade.append(shirt)
			rows.append(row)
			colours.append(shade)
		m.skin_rings(rows,colours)
		m.rod(UP*0.73,UP*0.86,0.079,Color("42a79b") if shirt==SHIRT else shirt.lightened(0.17),0.072,12)
		m.rod(UP*0.79,UP*0.824,0.078,accent,0.076,16,false)
		m.rod(UP*0.84,UP,0.061,SKIN,0.048,12)
	return m.bake()

const METAL := Color("afbdbe")

static func billhook() -> ArrayMesh:
	var m := MeshBuilder.new()
	# Local Y runs up the handle. The honed inside edge curves to the left.
	var h := Vector3(-0.02,0.0,-0.029)
	m.rod(h-UP*0.126,h+UP*0.19,0.025,Color("60301a"),0.021,11)
	m.rod(h-UP*0.112,h-UP*0.086,0.029,Color("ca853f"))
	for i in 9:
		m.rod(h+UP*(0.115-i*0.021),h+UP*(0.126-i*0.021),0.025,Color("b16b32"),0.024)
	m.rod(h+UP*0.16,h+UP*0.211,0.026,Color("de9640"),0.024,10)
	var spine := [Vector2(0.017,0.207),Vector2(0.041,0.348),Vector2(0.035,0.451),Vector2(0.002,0.508),Vector2(-0.075,0.553),Vector2(-0.144,0.542)]
	var edge := [Vector2(-0.016,0.207),Vector2(-0.04,0.337),Vector2(-0.05,0.402),Vector2(-0.063,0.443),Vector2(-0.097,0.485),Vector2(-0.144,0.542)]
	# Interpolate the spine and the edge separately to preserve the hooked
	# tip and the honed edge while rounding out the broad metal silhouette.
	const STEPS := 6
	for i in (spine.size()-1)*STEPS:
		var t := float(i)/STEPS
		var next_t := float(i+1)/STEPS
		var a := h+_blade_point(spine,t)
		var b := h+_blade_point(spine,next_t)
		var c := h+_blade_point(edge,next_t)
		var d := h+_blade_point(edge,t)
		var offset := Vector3.BACK*0.006
		m.quad(a+offset,b+offset,b-offset,a-offset,Color("283238"))
		for sign_z in [-1.0,1.0]:
			var z: Vector3 = offset*sign_z
			var u := a.lerp(d,0.74)+z*0.46
			var v := b.lerp(c,0.74)+z*0.46
			m.quad(a+z,b+z,v,u,Color("516372").lightened(0.046*t))
			m.quad(u,v,c,d,Color("dfebef"))
	return m.bake()

static func _blade_point(curve: Array, at: float) -> Vector3:
	var i := mini(floori(at),curve.size()-2)
	var p: Vector2 = curve[i].cubic_interpolate(curve[i+1],
		curve[maxi(0,i-1)],curve[mini(curve.size()-1,i+2)],at-i)
	return Vector3(p.x,p.y,0)

static func torso(shirt:=SHIRT, accent:=GOLD, style:=0) -> ArrayMesh:
	var m := MeshBuilder.new()
	# Each ring has a height, a half-width, a centre and a depth. The
	# shoulders taper into one continuous piece of cotton around the waist.
	var profile := [
		Vector4(-0.641,0.170,0.753,0.143),Vector4(-0.574,0.181,0.757,0.146),
		Vector4(-0.541,0.198,0.767,0.152),Vector4(-0.482,0.204,0.779,0.157),
		Vector4(-0.402,0.216,0.792,0.164),Vector4(-0.333,0.222,0.798,0.166),
		Vector4(-0.282,0.221,0.797,0.157),Vector4(-0.240,0.207,0.796,0.144),
		Vector4(-0.208,0.167,0.793,0.119),Vector4(-0.183,0.107,0.791,0.096),
		Vector4(-0.178,0.071,0.791,0.069)]
	var rows: Array[PackedVector3Array] = []
	var colours: Array[PackedColorArray] = []
	for section in profile:
		var row := PackedVector3Array()
		var shade := PackedColorArray()
		for j in 48:
			var t := j*TAU/48
			var folds := 1+0.012*sin(10*t+section.x*4)*smoothstep(0.37,0.56,-section.x)
			row.append(Vector3(section.y*sin(t)*folds,section.x,section.z+section.w*cos(t)*folds))
			var colour := shirt
			if style in [2,5,7] and j in [0,1,2,3,4,5,6,42,43,44,45,46,47] and section.x==profile[5].x:
				colour = shirt.lerp(accent,0.52)
			shade.append(colour)
		rows.append(row)
		colours.append(shade)
	m.skin_rings(rows,colours)
	# A button placket follows the front of the chest.
	for j in range(1,7):
		var a: Vector4 = profile[j]
		var b: Vector4 = profile[j+1]
		var x := Vector3.RIGHT*0.014
		var low := Vector3(0,a.x,a.z-a.w-0.004)
		var high := Vector3(0,b.x,b.z-b.w-0.004)
		m.quad(low+x,high+x,high-x,low-x,shirt.darkened(0.11))
		if j%2==1:
			m.oval(low+UP*0.011-Vector3.BACK*0.004,Vector3(0.008,0.008,0.004),accent if style==7 else CLOTH,10,6)
	# Pressed collar, pocket and a fine contrasting stitch on the sleeve side.
	for side in [-1,1]:
		var a := Vector3(0,-0.31,0.621)
		var b := Vector3(side*0.092,-0.18,0.69)
		var c := Vector3(side*0.144,-0.247,0.651)
		var d := Vector3(side*0.073,-0.299,0.622)
		if side>0: m.quad(a,d,c,b,shirt.lightened(0.145))
		else: m.quad(b,c,d,a,shirt.lightened(0.145))
		m.rod(d,c,0.0035,accent,-1,7)
	var pocket := Vector3(0.103,-0.399,0.640)
	var tilt := Basis(UP,-0.409)*Basis(Vector3.RIGHT,0.083)
	m.box(pocket,Vector3(0.083,0.081,0.009),shirt.darkened(0.10),tilt)
	m.box(pocket+tilt.y*0.038,Vector3(0.086,0.011,0.012),accent,tilt)
	if style in [1,4,6]:
		for i in 3:
			m.rod(Vector3(-0.133+i*0.021,-0.326,0.659-i*0.010),Vector3(-0.112+i*0.021,-0.471,0.641-i*0.008),0.004,accent,-1,7)
	if style==7:
		for side in [-1,1]:
			var mid := Vector3(side*0.067,-0.263,0.613)
			m.rod(Vector3(side*0.098,-0.187,0.687),mid,0.005,accent)
			m.rod(mid,Vector3(0,-0.355,0.612),0.005,accent)
		m.oval(Vector3(0,-0.36,0.612),Vector3(0.017,0.019,0.005),GOLD)
	# The cloth folds over the hips, joining the two moving leg sections.
	m.oval(Vector3(0,-0.677,0.718),Vector3(0.249,0.147,0.203),CLOTH,19,8)
	m.rod(Vector3(0,-0.563,0.76),Vector3(0,-0.691,0.72),0.173,CLOTH,0.208,16)
	m.rod(Vector3(0,-0.593,0.755),Vector3(0,-0.612,0.75),0.189,GOLD,0.19,16)
	m.box(Vector3(-0.051,-0.681,0.517),Vector3(0.019,0.164,0.011),GOLD,Basis(Vector3.BACK,-0.19))
	return m.bake()

static func foot(side: float) -> ArrayMesh:
	var m := MeshBuilder.new()
	m.oval(Vector3(0,-0.051,-0.043),Vector3(0.052,0.054,0.122),SKIN)
	for j in 5:
		var toe := Vector3(side*(j-2)*0.021,-0.063,-0.158+j*0.008)
		m.oval(toe,Vector3(0.014,0.021,0.038),SUN)
		m.oval(toe+Vector3(0,0.017,-0.017),Vector3(0.008,0.004,0.013),NAIL)
	return m.bake()

static func leg_piece(shin: bool) -> ArrayMesh:
	var m := MeshBuilder.new()
	if shin:
		m.rod(Vector3.ZERO,UP,0.069,SKIN,0.037,11)
		m.oval(UP*0.31,Vector3(0.077,0.31,0.077),SKIN,10,6)
		m.oval(Vector3.ZERO,Vector3(0.076,0.159,0.077),SKIN)
	else:
		m.rod(Vector3.ZERO,UP*0.90,0.125,CLOTH,0.11,13,false)
		m.rod(UP*0.73,UP*0.80,0.119,GOLD,0.116,13)
		m.rod(UP*0.665,UP*0.683,0.123,GOLD,0.122,13)
		m.rod(UP*0.86,UP,0.079,SKIN,0.067)
	return m.bake()

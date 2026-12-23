## A striped palm squirrel and the tell-tales tied to a windy trunk.
## These visuals follow the same clock as the host's climbing rules.
extends Node3D

const MeshBuilder = preload("res://art/mesh_builder.gd")
const UP := Vector3.UP
const FUR := Color("9d6238")
const STRIPE := Color("fff1ba")
const DARK := Color("352422")
var tail: Node3D
var feet: Array[Node3D] = []
var ribbons: Array[Node3D] = []

func build_squirrel() -> void:
	var m := MeshBuilder.new()
	m.oval(Vector3.ZERO,Vector3(0.105,0.204,0.115),FUR,16,10)
	m.oval(Vector3(0,0.201,0.005),Vector3(0.112,0.118,0.11),FUR.lightened(0.08),16,10)
	m.oval(Vector3(0,0.178,0.083),Vector3(0.078,0.064,0.068),STRIPE)
	m.oval(Vector3(0,0.2,0.145),Vector3(0.025,0.017,0.014),DARK)
	for side in [-1,1]:
		var ear := Vector3(0.077*side,0.29,-0.009)
		m.oval(ear,Vector3(0.041,0.06,0.023),FUR)
		m.oval(ear+Vector3(0,0,0.018),Vector3(0.027,0.046,0.011),Color("efab81"))
		var eye := Vector3(side*0.074,0.229,0.078)
		m.oval(eye,Vector3.ONE*0.029,DARK,12,7)
		m.oval(eye+Vector3(side*0.01,0.01,0.024),Vector3.ONE*0.008,Color.WHITE)
		for k in 3:
			m.rod(Vector3(side*0.032,0.182,0.14),Vector3(side*0.146,0.154+0.026*k,0.151),0.002,STRIPE,-1,4)
		for upper in [true,false]:
			var limb := MeshBuilder.new()
			var ankle := Vector3(side*0.065,0.066 if upper else -0.054,-0.111)
			limb.rod(Vector3.ZERO,ankle,0.037,FUR,0.022)
			limb.oval(ankle,Vector3(0.027,0.036,0.024),DARK)
			var foot := limb.attach(self,"Paw")
			foot.position = Vector3(side*0.063,0.089 if upper else -0.123,0)
			feet.append(foot)
	for k in [-1,0,1]:
		var prev := Vector3.ZERO
		for j in 12:
			var a := lerpf(-1.05,0.84,j/11.0)
			var now := Vector3(sin(k*0.65)*0.108*cos(a),0.204*sin(a),cos(k*0.65)*0.116*cos(a))
			if j: m.rod(prev,now,0.012,STRIPE,-1,6)
			prev = now
	m.attach(self,"Three stripes")
	var plume := MeshBuilder.new()
	for k in 13:
		var t := float(k)/12
		var r := 0.047+0.049*sin(PI*t)
		var colour := FUR.lerp(DARK,0.38 if k%3==0 else 0.06)
		if k>9: colour = colour.lerp(STRIPE,0.72)
		plume.oval(Vector3(0.062*sin(t*5),-0.38*sin(PI*t*0.78),0.41*t),Vector3(r,r*1.24,r),colour,10,6)
	tail = plume.attach(self,"Brush")
	tail.position.y = -0.133
	scale = Vector3.ONE*0.86

func scurry(t: float, centre: Vector3, angle: float, radius: float) -> void:
	var radial := Basis(UP,angle)
	position = centre+radial.z*(radius+0.105+0.041*absf(sin(t*9)))
	basis = radial*Basis(Vector3.BACK,-0.86*cos(t*1.32))
	tail.rotation.z = sin(t*5.6)*0.38
	tail.rotation.x = -0.12+0.15*sin(t*8.4)
	for k in feet.size():
		feet[k].rotation.x = sin(17*t+(PI if k in [0,3] else 0))*0.48

func build_ribbons() -> void:
	for i in 3:
		var m := MeshBuilder.new()
		for row in 3:
			var a := Vector3(row*0.21,0,0)
			var b := Vector3((row+1)*0.21,0,0)
			m.quad(a,b,b-UP*0.078,a-UP*0.078,Color("ff6935") if row!=1 else Color("fff6cb"))
		m.tri(Vector3(0.63,0,0),Vector3(0.8,0,0),Vector3(0.63,-0.078,0),Color("ffd55b"))
		var strip := m.attach(self,"Wind ribbon")
		strip.position = Vector3(0,-i*0.093,0.034*i)
		ribbons.append(strip)

func flutter(t: float, wind: float) -> void:
	for i in ribbons.size():
		var wave := t*(6.0+wind*9.0)+i*1.5
		ribbons[i].rotation = Vector3(0.31*sin(wave),0.18*cos(wave),lerpf(-1.13,0.04,wind)+0.14*sin(wave))

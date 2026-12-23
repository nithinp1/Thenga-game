## The cracked coconut, circling stars and water are made in metres.
extends Node3D
const Builder = preload("res://art/mesh_builder.gd")
const UP := Vector3.UP
var stars: Array[MeshInstance3D] = []
var drops: Array[MeshInstance3D] = []
var half: MeshInstance3D
var stream: MeshInstance3D

func _ready() -> void:
	var shell := Builder.new()
	# Match the rounded, three-lobed husk on the intact tender coconut.
	var rows: Array[PackedVector3Array] = []
	var shades: Array[PackedColorArray] = []
	var layers := [Vector2(-0.134,0.006),Vector2(-0.130,0.038),
		Vector2(-0.114,0.071),Vector2(-0.086,0.099),Vector2(-0.053,0.117),
		Vector2(-0.014,0.127),Vector2(0.014,0.127),Vector2(0.043,0.121)]
	for p in layers:
		var row := PackedVector3Array()
		var tint := PackedColorArray()
		for j in 40:
			var t := TAU*j/40
			var r: float = p.y*(1.0+0.046*cos(3*t))
			row.append(Vector3(r*sin(t),p.x,r*cos(t)))
			var green := Color("6d9820").lerp(Color("adce33"),smoothstep(-0.13,0.045,p.x))
			tint.append(green.darkened(0.05*pow(maxf(0,cos(t*6)),8)))
		rows.append(row)
		shades.append(tint)
	shell.skin_rings(rows,shades)
	shell.oval(UP*-0.132,Vector3(0.023,0.007,0.023),Color("704724"))
	shell.rod(UP*0.035,UP*0.061,0.122,Color("f5cb76"),0.107,28)
	shell.rod(UP*0.061,UP*0.075,0.108,Color("fff6d5"),0.101,28)
	shell.rod(UP*0.075,UP*0.078,0.078,Color("45adbb"),0.076,28)
	shell.rod(UP*0.078,UP*0.080,0.073,Color("88eaf3"),0.072,28)
	half = shell.attach(self,"Cracked thenga")
	var water := Builder.new()
	water.rod(Vector3.ZERO,UP,0.017,Color("85f8f4"),0.011,7)
	water.rod(Vector3(0.012,0,0),Vector3(0.009,1,0),0.005,Color("f5ffef"),0.004,5)
	stream = water.attach(self,"Coconut water")
	for i in 14:
		var drop := Builder.new()
		drop.oval(Vector3.ZERO,Vector3(0.012,0.022,0.012),Color("b6ffff") if i%2 else Color("5cdce8"),6,4)
		drops.append(drop.attach(self,"Splash"))
	for i in 3:
		var star := Builder.new()
		for j in 10:
			var a := Vector3.UP.rotated(Vector3.BACK,j*TAU/10)*(0.093 if j%2==0 else 0.043)
			var b := Vector3.UP.rotated(Vector3.BACK,(j+1)*TAU/10)*(0.043 if j%2==0 else 0.093)
			star.tri(Vector3.BACK*0.023,a,b,Color("fff07a") if j%2 else Color("ffb627"))
		var material := star.material()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		stars.append(star.attach(self,"Dazed",material))

func show_water(face: Vector3, age: float, fraction: float, rescuer, rise: float) -> void:
	var view := get_viewport().get_camera_3d()
	for i in stars.size():
		var a := i*TAU/3+age*3.42
		var star := stars[i]
		star.global_position = face+Vector3(cos(a)*0.34,0.46+sin(1.9*a)*0.057,sin(a)*0.34)
		if view: star.global_basis = view.global_basis*Basis(Vector3.BACK,a)
		star.visible = fraction<0.39 and rise<=0
	var side := global_basis.x
	var waiting := face+side*0.38
	waiting.y = 0.127
	var from := Vector3.BACK
	if rescuer:
		from = rescuer.ground-Vector3(face.x,0,face.z)
		if from.length_squared()>0.001: from = from.normalized()
		else: from = side
	var lift := smoothstep(0,0.32,fraction)
	var tilt := smoothstep(0.23,0.49,fraction)
	var pouring := fraction>0.4 and fraction<1 and rise<=0
	half.visible = face.y<0.85 and rise<=0.1
	half.global_position = waiting.lerp(face+UP*0.69+from*0.24,lift)
	half.global_basis = Basis(UP,atan2(from.x,from.z))*Basis(Vector3.RIGHT,-2.16*tilt)
	var lip := half.to_global(Vector3(0,0.075,-0.066))
	var target := face+UP*0.157
	stream.visible = pouring
	if pouring:
		var delta := target-lip
		stream.global_transform = Transform3D(Basis(Quaternion(UP,delta.normalized())).scaled_local(Vector3(1,delta.length(),1)),lip)
	for i in drops.size():
		var drop := drops[i]
		drop.visible = pouring
		if not pouring: continue
		var t := fposmod(age*2.9+i*0.346,1.0)
		drop.global_position = target+Vector3(cos(i*2.4)*t*0.29,0.13*sin(t*PI)-t*t*0.19,sin(i*2.4)*t*0.29)

## Separate silhouettes and matching cotton head wraps keep crewmates readable
## from the crown. The model faces +Z before being fitted to the climber.
extends RefCounted
const Builder = preload("res://art/mesh_builder.gd")
const Skins = preload("res://art/crew_skins.gd")
const SKIN := Color("b86441")
const CHEEK := Color("c8774e")
const DARK := Color("292126")
const PAPER := Color("fff2d4")

static func build(parent: Node3D, style: int, shirt: Color) -> Node3D:
	var mesh := Builder.new()
	var hair := Color("312329")
	if style==2 or style==6: hair = Color("533326")
	if style==5: hair = Color("766e66")
	var band: Color = Skins.ACCENTS[style]
	var beard := style in [2,3,5]
	var curls := style in [1,4]
	var cap := style in [5,6]
	mesh.oval(Vector3(0,0,0),Vector3(0.171,0.195,0.168),CHEEK,18,12)
	mesh.oval(Vector3(0,-0.072,0.032),Vector3(0.148,0.131,0.142),SKIN,18,10)
	mesh.oval(Vector3(0,0.07,-0.054),Vector3(0.189,0.163,0.154),hair,17,11)
	for side in [-1.0,1.0]:
		mesh.oval(Vector3(0.159*side,-0.013,-0.012),Vector3(0.04,0.049,0.035),CHEEK,11)
		mesh.oval(Vector3(0.153*side,0.054,0.029),Vector3(0.025,0.051,0.071),hair)
		mesh.oval(Vector3(0.063*side,0.001,0.157),Vector3(0.044,0.038,0.02),PAPER,12,8)
		mesh.oval(Vector3(0.06*side,0.001,0.174),Vector3(0.019,0.024,0.011),DARK)
		mesh.oval(Vector3(0.055*side,0.013,0.184),Vector3.ONE*0.006,Color.WHITE)
		mesh.rod(Vector3(0.023*side,0.047,0.164),Vector3(0.111*side,0.053,0.123),0.013,hair,0.010)
		if style not in [1,6]:
			mesh.oval(Vector3(0.049*side,-0.083,0.174),Vector3(0.059,0.021,0.018),hair,12,6,Basis(Vector3.BACK,side*-0.26))
		if beard:
			mesh.oval(Vector3(0.12*side,-0.097,0.069),Vector3(0.031,0.078,0.054),hair,10,6,Basis(Vector3.BACK,side*0.32))
	if beard:
		mesh.oval(Vector3(0,-0.139,0.079),Vector3(0.13,0.076,0.089),hair,14,8)
	mesh.oval(Vector3(0,-0.043,0.178),Vector3(0.035,0.04,0.035),CHEEK,12)
	if not cap:
		mesh.oval(Vector3(0,0.16,-0.006),Vector3(0.184,0.078,0.175),hair,19,9)
		for j in (11 if curls else 8):
			var a := j*TAU/(11.0 if curls else 8.0)
			var size := (0.092 if curls else 0.076)+0.006*sin(a*5)
			mesh.oval(Vector3(0.102*cos(a),0.176+sin(4*a)*0.009,0.080*sin(a)),Vector3.ONE*size,hair,11,7)
	mesh.rod(Vector3(0,0.071,0),Vector3(0,0.144,-0.013),0.189,band,0.192,21)
	mesh.rod(Vector3(0,0.084,0),Vector3(0,0.095,-0.002),0.192,PAPER,0.193,21)
	mesh.rod(Vector3(0,0.127,-0.011),Vector3(0,0.135,-0.012),0.194,shirt.darkened(0.16),0.194,21)
	mesh.oval(Vector3(-0.119,0.104,-0.149),Vector3(0.067,0.055,0.059),shirt,11,7)
	mesh.rod(Vector3(-0.124,0.095,-0.154),Vector3(-0.224,-0.068,-0.261),0.041,band,0.025,6)
	mesh.rod(Vector3(-0.117,0.085,-0.15),Vector3(-0.2,0.065,-0.302),0.033,shirt,0.026,6)
	# Each extra silhouette is modelled in the same coordinate system as
	# the eyes. It follows the head through climbs, jumps and knockouts.
	if style in [1,2,5,6]:
		_glasses(mesh,style in [2,5],band)
	if style==3 or style==7:
		mesh.oval(Vector3(0,0.23,-0.119),Vector3(0.093,0.101,0.088),hair,18,11)
		mesh.rod(Vector3(0,0.187,-0.118),Vector3(0,0.209,-0.118),0.086,band,0.091,20)
	if style==4:
		for side in [-1,1]:
			mesh.rod(Vector3(side*0.059,-0.086,0.176),Vector3(side*0.129,-0.057,0.149),0.024,hair,0.008,12)
			mesh.oval(Vector3(side*0.155,-0.052,0.019),Vector3(0.012,0.015,0.012),band)
	if cap:
		# Two peaked caps seen from the tree or from the front.
		mesh.oval(Vector3(0,0.155,-0.019),Vector3(0.211,0.144,0.21),shirt,26,13)
		mesh.oval(Vector3(0,0.107,0.181),Vector3(0.18,0.017,0.127),band,21,7)
		mesh.oval(Vector3(0,0.287,-0.018),Vector3(0.028,0.024,0.028),band)
		mesh.oval(Vector3(0,0.19,0.188),Vector3(0.042,0.042,0.012),band)
		mesh.rod(Vector3(0,0.165,0.201),Vector3(0,0.211,0.201),0.007,shirt,-1,8)
	if style==7:
		for side in [-1,1]:
			mesh.rod(Vector3(side*0.045,-0.079,0.173),Vector3(side*0.126,-0.106,0.134),0.025,hair,0.009,11)
		mesh.oval(Vector3(0,0.063,0.166),Vector3(0.022,0.008,0.008),PAPER)
		mesh.oval(Vector3(0,0.062,0.173),Vector3.ONE*0.007,Color("c13928"))
	var head := mesh.attach(parent,"Head")
	head.position = Vector3(0,0.015,0.777)
	var lips := Builder.new()
	lips.oval(Vector3.ZERO,Vector3(0.044,0.018,0.01),Color("50202b"))
	lips.oval(Vector3(0,0.005,0.004),Vector3(0.037,0.007,0.009),PAPER)
	lips.attach(head,"Voice").position = Vector3(0,-0.117,0.168)
	var neck := Builder.new()
	neck.rod(Vector3(0,-0.27,0.8),Vector3(0,-0.086,0.775),0.083,SKIN,0.077)
	neck.rod(Vector3(0,-0.228,0.793),Vector3(0,-0.175,0.782),0.122,shirt.lightened(0.08),0.098)
	neck.attach(parent,"Collar")
	return head

static func _glasses(mesh, dark: bool, accent: Color) -> void:
	var rim := accent.darkened(0.12) if dark else DARK
	mesh.rod(Vector3(-0.023,0.007,0.195),Vector3(0.023,0.007,0.195),0.007,rim)
	for side in [-1,1]:
		var centre := Vector3(side*0.071,0.002,0.188)
		var tilt := Basis(Vector3.UP,side*0.25)
		if dark:
			mesh.oval(centre,Vector3(0.056,0.043,0.009),Color("142937"),20,9,tilt)
			mesh.rod(centre+tilt*Vector3(-0.02,0.008,0.01),centre+tilt*Vector3(0.006,0.026,0.01),0.003,Color("88bbbf"))
		for i in 18:
			var t := TAU*i/18
			var s := TAU*(i+1)/18
			var a := centre+tilt*Vector3(0.054*cos(t),0.043*sin(t),0)
			var b := centre+tilt*Vector3(0.054*cos(s),0.043*sin(s),0)
			mesh.rod(a,b,0.0045,rim,-1,6,false)
		mesh.rod(centre+tilt.x*side*0.053,Vector3(side*0.166,0.026,-0.006),0.006,rim)

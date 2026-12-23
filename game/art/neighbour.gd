## Original low-poly neighbour. +Z is forward. Pivot parts at the joints.
extends RefCounted
const Builder = preload("res://art/mesh_builder.gd")
const SKIN := Color("ac5a38")
const SUN := Color("c87248")
const HAIR := Color("372629")
const IVORY := Color("fff1cd")
const GOLD := Color("e9af36")
const BLACK := Color("16252b")
const UP := Vector3.UP

static func head(parent: Node3D, senior: bool) -> Node3D:
	var m := Builder.new()
	var hair := Color("70615b") if senior else HAIR
	m.oval(Vector3(0,0.015,0),Vector3(0.205,0.226,0.197),SUN,19,13)
	m.oval(Vector3(0,-0.091,0.051),Vector3(0.183,0.14,0.157),SKIN,19,9)
	m.oval(Vector3(0,0.038,-0.075),Vector3(0.219,0.207,0.163),hair,16,11)
	for side in [-1.0,1.0]:
		m.oval(Vector3(side*0.191,-0.017,0),Vector3(0.038,0.061,0.038),SKIN,10)
		m.oval(Vector3(side*0.207,-0.019,0.019),Vector3(0.017,0.035,0.021),Color("8a4936"))
		m.oval(Vector3(side*0.174,0.081,-0.004),Vector3(0.042,0.099,0.116),hair,11,6)
		m.oval(Vector3(side*0.094,0.148,0.085),Vector3(0.082,0.034,0.065),hair,11,5,Basis(Vector3.BACK,-side*0.34))
		m.oval(Vector3(side*0.087,-0.066,0.155),Vector3(0.071,0.067,0.044),SUN)
		m.oval(Vector3(side*0.077,0.019,0.178),Vector3(0.052,0.041,0.032),IVORY,13,8)
		m.oval(Vector3(side*0.068,0.025,0.203),Vector3(0.020,0.026,0.012),BLACK,11,6)
		m.oval(Vector3(side*0.061,0.034,0.214),Vector3.ONE*0.006,IVORY)
		# Wide spectacles.
		for k in 16:
			var a := k*TAU/16
			var b := (k+1)*TAU/16
			var centre := Vector3(side*0.083,0.017,0.217)
			m.rod(centre+Vector3(0.076*cos(a),0.056*sin(a),0),centre+Vector3(0.076*cos(b),0.056*sin(b),0),0.007,BLACK,-1,6,false)
		m.rod(Vector3(side*0.158,0.018,0.219),Vector3(side*0.203,0.039,0.008),0.008,BLACK)
		m.oval(Vector3(side*0.058,-0.088,0.221),Vector3(0.071,0.03,0.021),hair,11,6,Basis(Vector3.BACK,-side*0.22))
		m.rod(Vector3(side*0.097,-0.095,0.222),Vector3(side*0.138,-0.125,0.181),0.019,hair,0.004)
	m.rod(Vector3(-0.019,0.013,0.218),Vector3(0.019,0.013,0.218),0.008,BLACK)
	m.oval(Vector3(0,-0.041,0.211),Vector3(0.049,0.049,0.054),SUN,11,7)
	var head_node := m.attach(parent,"Uncle")
	for side in [-1.0,1.0]:
		var eyebrow := Builder.new()
		eyebrow.rod(Vector3(-side*0.056,0,0.016),Vector3(side*0.058,0,-0.022),0.017,hair,0.012)
		var brow := eyebrow.attach(head_node,"LeftBrow" if side<0 else "RightBrow")
		brow.position = Vector3(side*0.081,0.092,0.185)
	var lip := Builder.new()
	lip.oval(Vector3.ZERO,Vector3(0.057,0.027,0.012),Color("512427"),12,7)
	lip.oval(Vector3(0,-0.012,0.005),Vector3(0.036,0.012,0.009),Color("ff8573"))
	var mouth := lip.attach(head_node,"Mouth")
	mouth.position = Vector3(0,-0.13,0.21)
	return head_node

static func shirt(parent: Node3D, colour: Color) -> Node3D:
	var m := Builder.new()
	m.rod(Vector3(0,0.03,0),Vector3(0,0.53,0),0.242,colour,0.217,13)
	m.oval(Vector3(0,0.227,0.058),Vector3(0.247,0.288,0.21),colour,13,9)
	m.oval(Vector3(0,0.506,0),Vector3(0.303,0.119,0.203),colour,14,8)
	m.rod(UP*0.51,UP*0.72,0.096,SKIN,0.086,10)
	m.rod(UP*0.524,UP*0.611,0.138,colour.lightened(0.18),0.129,12)
	for side in [-1.0,1.0]:
		m.tri(Vector3(side*0.14,0.59,0.052),Vector3(0,0.52,0.199),Vector3(side*0.13,0.412,0.207),colour.lightened(0.26))
	m.box(Vector3(-0.123,0.351,0.213),Vector3(0.125,0.12,0.018),colour.darkened(0.16))
	m.box(Vector3(-0.123,0.409,0.22),Vector3(0.13,0.018,0.018),colour.lightened(0.12))
	m.box(Vector3(-0.098,0.423,0.23),Vector3(0.013,0.081,0.012),BLACK)
	for j in 5:
		var h := j*0.088+0.10
		m.oval(Vector3(0,h,0.264-0.69*pow(h-0.216,2)),Vector3.ONE*0.013,IVORY)
	return m.attach(parent,"CottonShirt")

static func waist(parent: Node3D) -> Node3D:
	var m := Builder.new()
	m.rod(Vector3(0,0.184,0),Vector3(0,0.93,0),0.293,IVORY,0.227,16)
	m.rod(UP*0.225,UP*0.26,0.294,GOLD,0.29,16)
	m.rod(UP*0.872,UP*0.924,0.231,Color("fffcdf"),0.237,16)
	m.box(Vector3(0.078,0.541,0.244),Vector3(0.028,0.70,0.015),GOLD,Basis(Vector3.RIGHT,-0.096))
	return m.attach(parent,"Cloth")

static func arm(parent: Node3D, colour: Color) -> Node3D:
	var m := Builder.new()
	m.oval(Vector3(0,-0.034,0),Vector3(0.094,0.102,0.104),colour)
	m.rod(Vector3.ZERO,-UP*0.232,0.097,colour,0.084,11)
	m.rod(-UP*0.201,-UP*0.247,0.092,colour.lightened(0.16))
	m.rod(-UP*0.235,-UP*0.348,0.068,SKIN,0.056)
	m.rod(-UP*0.34,Vector3(0,-0.505,0.185),0.059,SKIN,0.041)
	m.oval(Vector3(0,-0.508,0.195),Vector3(0.059,0.082,0.06),SUN)
	return m.attach(parent,"Arm")

static func paper(parent: Node3D) -> Node3D:
	var m := Builder.new()
	var rot := Basis(Vector3.BACK,0.074)
	m.box(Vector3.ZERO,Vector3(0.285,0.382,0.025),IVORY,rot)
	m.box(Vector3(-0.008,0.12,0.016),Vector3(0.234,0.038,0.008),Color("a73526"),rot)
	m.box(Vector3(-0.048,0.01,0.018),Vector3(0.117,0.115,0.008),Color("739594"),rot)
	for j in 10:
		m.box(Vector3(0.081,0.073-j*0.016,0.019),Vector3(0.069,0.006,0.008),BLACK,rot)
	for j in 5:
		m.box(Vector3(0.015,-0.09-j*0.016,0.019),Vector3(0.22,0.006,0.008),BLACK,rot)
	return m.attach(parent,"Newspaper")

static func slipper() -> ArrayMesh:
	var m := Builder.new()
	m.oval(Vector3.ZERO,Vector3(0.074,0.026,0.16),Color("263957"),13,6)
	m.oval(UP*0.014,Vector3(0.071,0.018,0.157),Color("ffc775"),13,5)
	for side in [-1.0,1.0]:
		m.rod(Vector3(0,0.073,0.068),Vector3(side*0.065,0.025,-0.022),0.015,Color("2860a1"))
	return m.bake()

@tool
## Leaf shapes shared by the playable palm and the distant grove.
extends RefCounted

const MeshBuilder = preload("res://art/mesh_builder.gd")
const UP := Vector3.UP

static func radial(theta: float) -> Vector3:
	return Vector3(sin(theta), 0, cos(theta))

## A quadratic arch. The stem and all the leaflets follow the same curve.
static func rib(t: float, span: float, lift: float, sag: float) -> Vector3:
	return Vector3(0, t * (lift - sag * t), span * t)

static func frond(m, rng: RandomNumberGenerator, span: float, lift: float, sag: float, dry: bool, detail: int) -> void:
	var stem := Color("c27b2f") if dry else Color("a7ba38")
	var leaf := Color("d18530") if dry else Color("218538").lerp(Color("79af34"), rng.randf())
	var steps := 12 if detail > 12 else 6
	var radius := 0.052 if dry else 0.042
	for j in steps:
		var t := float(j) / steps
		var u := float(j + 1) / steps
		if dry and detail>12 and j==0:
			t = 0.205/span
		m.rod(rib(t,span,lift,sag),rib(u,span,lift,sag),radius*(1.0-t)+0.006,stem,radius*(1.0-u)+0.005,6 if detail > 12 else 4,false)
	for side in [-1.0, 1.0]:
		for k in detail:
			var t := 0.14 + (k + rng.randf_range(-0.15,0.15)) * 0.83 / detail
			if dry and rng.randf() < 0.12:
				continue
			var width := (0.23 + 0.42 * sin(t * PI)) * rng.randf_range(0.81,1.09)
			var root := rib(t,span,lift,sag)
			var edge := rib(t + 0.84 / detail,span,lift,sag)
			var mid := (root + edge) * 0.5
			var push := Vector3(side*width, width * (-0.62 if dry else -0.35) + rng.randf_range(-0.12,0.04), width*(0.28+t*0.7))
			var tip := mid + push + UP * (lift - 2.0*sag*t) * 0.09
			var rise := UP * width * (0.12 if dry else 0.21)
			var a := root.lerp(tip,0.58) + rise - (edge-root)*0.15
			var b := edge.lerp(tip,0.58) + rise + (edge-root)*0.15
			var tint := leaf.lerp(Color("ffd868") if dry else Color("a8c441"),rng.randf_range(0.0,0.4)).darkened(rng.randf_range(0.0,0.21))
			if detail > 12:
				m.quad(root,edge,b,a,tint)
				m.tri(a,b,tip,tint.lightened(0.08))
			else:
				m.tri(root,edge,tip,tint)

static func grove_tree(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := MeshBuilder.new()
	var top := Vector3.ZERO
	var bend := rng.randf_range(-2.0,2.0)
	for i in 16:
		var t := (i+1.0)/16
		var p := Vector3(bend * sin(t*1.7),t * 9.0,0)
		m.rod(top,p,0.225-0.095*t,Color("937559").darkened(rng.randf()*0.16),0.197-0.085*t,7,false)
		top = p
	for j in 14:
		var pitch := float(j) / 14
		m.frame = Transform3D(Basis(UP, j * 2.4),top + UP*pitch*0.37)
		frond(m, rng, 3.55-pitch*0.85, 0.7+pitch*5.0, 2.9, j==0, 9)
	return m.bake()

static func banana(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := MeshBuilder.new()
	m.rod(Vector3.ZERO,UP*1.85,0.14,Color("949338"),0.075)
	for j in 11:
		m.frame = Transform3D(Basis(UP, j*2.4),UP * (1.5 + 0.046 * j))
		var lift := j*0.33 + 0.8
		var span := 2.0 - j*0.12
		var tint := Color("448439").lerp(Color("a8d135"),rng.randf())
		for k in 12:
			var t := k/12.0
			var u := (k+1)/12.0
			var a := rib(t,span,lift,1.9)
			var b := rib(u,span,lift,1.9)
			m.rod(a,b,0.025*(1.1-t),Color("bbc947"),0.025*(1.1-u),4,false)
			for side in [-1.0,1.0]:
				var c := Vector3(side,-0.4,0.25) * 0.34
				var w := rng.randf_range(0.93,1.05)
				m.quad(a,b,b+c*(sin(PI*u)*w),a+c*(sin(PI*t)*w),tint.darkened(rng.randf()*0.12))
	return m.bake()

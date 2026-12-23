## Reuse the slip's ten constrained body points. Every peer starts with the
## same impulse in the hit direction and advances at the same 120 Hz.
extends "res://scripts/fall.gd"

const Splash = preload("res://art/revive.gd")
const POUR_TIME := 1.65
const WAKE_TIME := 0.66
const SETTLE := 3.4
const HEAD := Vector3(0,0.015,0.777)
const OFFSET := Vector3(0,0,-0.793)
var helper := 0
var poured := 0.0
var waking := 0.0
var kit: Node3D
var frame := Transform3D.IDENTITY
var face := Vector3.ZERO
var roots: Array[Vector3] = []

func begin(p) -> void:
	for tree in p.harvest.palms: roots.append(tree.position)
	floor_y = -(p.height+p.EYE_LEVEL)
	p.position = p.ground-Vector3.UP*floor_y
	p.basis = Basis(UP,p.yaw)
	p.body.position = OFFSET
	p.body.set_down(true)
	frame = p.body.global_transform
	camera_start = Vector3(0,0,0.68)
	# Feet drag, hips follow and the head goes back first.
	_point(Vector3(0,-0.26,0.793),0.186,Vector3(0.29,0.85,2.95))
	_point(Vector3(0,-0.657,0.744),0.193,Vector3(0.17,0.31,1.54))
	for i in 2:
		var s := 2.0*i-1.0
		_point(Vector3(s*0.33,-0.49,0.57),0.07,Vector3(s*1.41,0.98,0.22))
		_point(Vector3(s*0.44,-0.63,0.33),0.075,Vector3(s*2.42,1.94,-0.59))
		_point(Vector3(s*0.14,-1.08,0.665),0.09,Vector3(s*0.52,-0.35,0.16))
		_point(Vector3(s*0.16,-1.49,0.795),0.093,Vector3(s*0.26,-0.21,-0.45))
	kit = Splash.new()
	p.add_child(kit)
	face = frame*HEAD

# Unlike the tree fall the pivot is right under the worker. Collide with
# the real trunk in yard space and keep the body inside the boundary.
func _contact(i: int, bounce: bool) -> void:
	var r := sizes[i]
	var world := frame*pos[i]
	var point := Vector3(world.x,0,world.z)
	for root in roots:
		var radial := point-root
		if radial.length_squared()<(0.24+r)*(0.24+r):
			point = root+(radial.normalized() if not radial.is_zero_approx() else frame.basis.z)*(0.24+r)
	var x := clampf(point.x,-8.08,8.08)
	var z := clampf(point.z,-9.89,8.21)
	if world.x!=x or world.z!=z:
		pos[i] += frame.basis.inverse()*Vector3(x-world.x,0,z-world.z)
	if pos[i].y<floor_y+r:
		if i==CHEST or i==HIPS: landed = true
		var v := pos[i]-old[i]
		pos[i].y = floor_y+r
		if bounce:
			old[i] = pos[i]-v*Vector3(0.66,-0.16 if v.y<0 else 0.0,0.66)

func _step() -> void:
	super._step()
	var neck := (pos[CHEST]-pos[HIPS]).normalized()
	var skull := pos[CHEST]+neck*0.275
	pos[CHEST].y += maxf(0,floor_y+0.216-skull.y)*0.84

func advance_time(delta: float) -> void:
	if age<SETTLE: simulate(minf(SETTLE-age,delta))
	else: age += delta

func place(p) -> void:
	super.pose(p,0.0)
	var body = p.body
	body.head.basis = Basis(UP,PI)*Basis(Vector3.BACK,0.09)
	face = body.shirt.to_global(HEAD)
	var up := smoothstep(0.0,WAKE_TIME,waking)
	var rescuer = p.crew.workers.get(helper)
	kit.show_water(face,age,poured/POUR_TIME,rescuer,up)
	if body.first_person:
		# See your own ragdoll and the player who comes running over.
		var middle: Vector3 = body.to_global((pos[CHEST]+pos[HIPS])*0.5)
		var out := Vector3(middle.x,0,middle.z)
		out -= p.harvest.closest(out).position
		if out.length()<0.01: out = Vector3.BACK
		var direction := out.normalized().rotated(UP,0.98)
		var at := middle+direction*2.56+UP*1.63
		var projected: Vector3 = p._inside_yard(Vector3(at.x,0,at.z))
		at.x = projected.x
		at.z = projected.z
		if Vector2(at.x-middle.x,at.z-middle.z).length()<0.55:
			at = middle+UP*2.4-direction*0.96
		p.eyes.global_position = at.lerp(middle+direction*1.48+UP*1.29,up)
		p.eyes.look_at(middle+UP*0.15)
	else:
		p.eyes.global_position = face

func clear(p) -> void:
	p.body.set_down(false)
	if is_instance_valid(kit): kit.queue_free()

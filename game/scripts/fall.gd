## Lightweight ragdoll for a missed catch. All coordinates remain in metres
## relative to the tree at the instant the player's hands let go.
extends RefCounted

const UP := Vector3.UP
const CHEST := 0
const HIPS := 1
const GRAVITY := 9.81
const STEP := 1.0/120.0
var pos: Array[Vector3] = []
var old: Array[Vector3] = []
var sizes: Array[float] = []
var floor_y: float
var landed := false
var remainder := 0.0
var torso_basis := Basis.IDENTITY
var camera_start: Vector3
var age := 0.0

func _point(position: Vector3, radius: float, velocity: Vector3) -> void:
	pos.append(position)
	old.append(position-velocity*STEP)
	sizes.append(radius)

func start(player) -> void:
	floor_y = -(player.height+player.EYE_LEVEL)
	camera_start = player.eyes.position
	# The shoulders kick back and the legs slide down the bark.
	_point(Vector3(0,-0.26,0.793),0.18,Vector3(0.24,-1.65,1.96))
	_point(Vector3(0,-0.657,0.714),0.18,Vector3(0.147,-1.57,1.02))
	for i in 2:
		var parts: Dictionary = player.body.limbs[i]
		var side := 2.0*i-1.0
		_point(parts.forearm.position,0.062,Vector3(side*1.47,-0.25,0.12))
		_point(parts.hand.position,0.065,Vector3(side*1.76,0.73,0.49))
		_point(parts.shin.position,0.095,Vector3(side*0.44,-1.81,0.18))
		_point(parts.foot.position,0.091,Vector3(side*0.52,-1.81,-0.43))

func _step() -> void:
	for i in pos.size():
		var delta := (pos[i]-old[i])*0.994
		old[i] = pos[i]
		pos[i] += delta - UP*GRAVITY*STEP*STEP
	# Constrain segment length, then push overlaps out of the trunk and yard.
	for pass_index in 5:
		_link(CHEST,HIPS,0.405)
		var up := (pos[CHEST]-pos[HIPS]).normalized()
		var right := Vector3.RIGHT.slide(up).normalized()
		torso_basis = Basis(right,up,right.cross(up))
		for side_index in 2:
			var first := 2+4*side_index
			var side := 2.0*side_index-1.0
			_anchor(first,pos[CHEST]+right*side*0.195,0.331)
			_link(first,first+1,0.329)
			_anchor(first+2,pos[HIPS]+right*side*0.109,0.432)
			_link(first+2,first+3,0.441)
			# Keep the knees and elbows on their own side of the torso.
			for joint in [first, first+2]:
				var mid := pos[CHEST] if joint==first else pos[HIPS]
				var separation := (pos[joint]-mid).dot(right)*side
				pos[joint] += right*side*maxf(0.0,0.18-separation)
		for i in pos.size():
			_contact(i,pass_index==0)

func _contact(i: int, bounce: bool) -> void:
	var radius := sizes[i]
	var away := Vector3(pos[i].x,0,pos[i].z)
	if away.length()<0.257+radius:
		pos[i] += away.normalized()*(0.257+radius-away.length())
	if pos[i].y<floor_y+radius:
		if i==CHEST or i==HIPS:
			landed = true
		var v := pos[i]-old[i]
		pos[i].y = floor_y+radius
		if bounce and v.y<0:
			old[i] = pos[i]-v*Vector3(0.72,-0.14,0.72)

func _link(i: int, j: int, length: float) -> void:
	var d := pos[j]-pos[i]
	var shift := (d-d.normalized()*length)*0.5
	pos[i] += shift
	pos[j] -= shift

func _anchor(i: int, anchor: Vector3, length: float) -> void:
	pos[i] = anchor+(pos[i]-anchor).normalized()*length

func simulate(dt: float) -> void:
	age += dt
	remainder += dt
	while remainder>=STEP:
		_step()
		remainder -= STEP

func pose(player, getting_up: float) -> void:
	var body = player.body
	var right := torso_basis.x
	body.shirt.transform = Transform3D(torso_basis,pos[CHEST]-torso_basis*Vector3(0,-0.26,0.793))
	for i in 2:
		var side := 2.0*i-1.0
		var l: Dictionary = body.limbs[i]
		var first := 2+4*i
		body._bone(l.arm,pos[CHEST]+right*side*0.195,pos[first])
		body._bone(l.forearm,pos[first],pos[first+1])
		l.hand.transform = Transform3D(Basis(Quaternion(UP,(pos[first+1]-pos[first]).normalized())),pos[first+1])
		body._bone(l.thigh,pos[HIPS]+right*side*0.109,pos[first+2])
		body._bone(l.shin,pos[first+2],pos[first+3])
		l.foot.transform = Transform3D(torso_basis,pos[first+3])
	var eye := pos[CHEST]+torso_basis*Vector3(0,0.27,-0.202)
	eye = camera_start.lerp(eye,smoothstep(0,0.2,age))
	eye.y = maxf(eye.y,floor_y+0.26)
	player.eyes.position = eye.lerp(Vector3(0,floor_y+player.EYE_LEVEL,0.76),getting_up)
	var roll: float = 0.19*sin(age*8.0)*exp(-age)*player.camera_motion
	var tilt: float = lerpf(player.pitch,0.92,smoothstep(0,0.71,age))
	player.eyes.rotation = Vector3(lerpf(tilt,0.04,getting_up),player.yaw*(1.0-smoothstep(0,0.42,age)),roll)
	body.visible = getting_up<0.17

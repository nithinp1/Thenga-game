## The customer walks through the working area, pauses and reads his paper.
## His reaction is a function of his temperament and previous direct hits.
extends Node3D

const Model = preload("res://art/neighbour.gd")
const UP := Vector3.UP
const ROUTE := [
	Vector3(-1.72,0,1.36), Vector3(-2.45,0,2.02), Vector3(-0.72,0,1.92),
	Vector3(1.35,0,2.35), Vector3(1.7,0,0.35), Vector3(0.34,0,1.04)
]
signal shout(line: String, meaning: String)
signal flick(start: Vector3)

var hot := false
var nickname := ""
var hits := 0
var route_index := 0
var rest := 2.45
var pace := 0.0
var reaction := 0.0
var reaction_length := 0.0
var startled := false
var angry := false
var preparing := false
var step_aside := 0.0
var age := 0.0
var torso: Node3D
var head: Node3D
var mouth: Node3D
var jaw_open := 0.0
var paper: Node3D
var brows: Array[Node3D] = []
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var sandal: MeshInstance3D

func _ready() -> void:
	var guest: int = get_tree().get_meta("guest",0)
	hot = guest%2==0
	nickname = "BABU CHETTAN" if hot else "SASI CHETTAN"
	var shirt_colour := Color("f05c32") if hot else Color("349db8")
	position = ROUTE[0]
	Model.waist(self)
	torso = Model.shirt(self,shirt_colour)
	torso.position = UP*0.875
	head = Model.head(torso,not hot)
	head.position = UP*0.766
	mouth = head.get_node("Mouth")
	brows.assign([head.get_node("LeftBrow"),head.get_node("RightBrow")])
	for i in 2:
		var side := 2.0*i-1.0
		var arm := Model.arm(torso,shirt_colour)
		arm.position = Vector3(0.264*side,0.5,0)
		arms.append(arm)
		var leg := Model.Builder.new()
		leg.rod(UP*0.028,UP*0.39,0.051,Model.SKIN,0.076)
		leg.oval(Vector3(0,0.036,0.036),Vector3(0.064,0.055,0.116),Model.SKIN)
		var foot := leg.attach(self,"Foot")
		foot.position = Vector3(0.108*side,0.038,0)
		var shoe := MeshInstance3D.new()
		shoe.mesh = Model.slipper()
		foot.add_child(shoe)
		shoe.position.z = 0.04
		legs.append(foot)
	paper = Model.paper(arms[1])
	paper.position = Vector3(-0.114,-0.521,0.243)
	sandal = MeshInstance3D.new()
	sandal.mesh = Model.slipper()
	arms[0].add_child(sandal)
	sandal.position = Vector3(0,-0.591,0.238)
	sandal.rotation.x = 1.37
	sandal.visible = false

# Animation timing is independent of sound. A hit can still advance
# the chappal wind-up while the meme sounds are turned off.
func react(seconds:=2.4) -> void:
	reaction_length = seconds
	reaction = seconds

## Every extra hit shortens the wind-up and speeds up his throw.
func escalation() -> int:
	return maxi(0,hits-(2 if hot else 3))

func wind_up() -> float:
	return 1.10-0.052*escalation()

func bonk() -> void:
	hits += 1
	startled = true
	angry = hot or hits>=2
	preparing = hits>=(2 if hot else 3)
	react()

func property_hit() -> void:
	angry = true
	react()

func warn() -> void:
	if reaction>0.0 or step_aside>0.0: return
	step_aside = 4.0
	route_index = 4
	rest = 0.0
	shout.emit("ശരി, ശരി!", "All right, I'm moving!")

func tick(dt: float, watching: bool, active: bool) -> void:
	age += dt
	var walking := false
	var lift := 0.0
	if reaction>0.0:
		var elapsed := reaction_length-reaction
		reaction = maxf(0.0,reaction-dt)
		rotation.y = lerp_angle(rotation.y,atan2(-position.x,-position.z),1.0-exp(-dt*12.0))
		if startled:
			lift = maxf(0,sin(minf(1.0,elapsed/0.54)*PI))*(0.23+minf(hits,3)*0.085+0.019*escalation())
		if preparing and elapsed>wind_up():
			preparing = false
			flick.emit(sandal.global_position)
		if reaction<=0:
			startled = false
			angry = false
			rest = 0.82
	elif active:
		step_aside = maxf(0.0,step_aside-dt)
		if rest>0.0:
			rest -= dt
			if rest<=0.0: route_index = (route_index+1)%ROUTE.size()
		else:
			var delta: Vector3 = ROUTE[route_index]-position
			if delta.length()<0.032:
				rest = 2.5 if route_index<3 else 1.22
			else:
				var speed := 2.28 if step_aside>0 else 0.91
				walking = true
				pace += dt*speed*8.6
				position = position.move_toward(ROUTE[route_index],dt*speed)
				rotation.y = lerp_angle(rotation.y,atan2(delta.x,delta.z),1.0-exp(-dt*8.0))
			if watching and route_index==3 and step_aside<=0:
				route_index = 0
		if not walking and watching:
			rotation.y = lerp_angle(rotation.y,atan2(-position.x,-position.z),1.0-exp(-dt*3.0))
	position.y = lift
	var stride := sin(pace) if walking else 0.0
	var reading := not walking and not watching and reaction<=0.0
	var talk := reaction>0.0
	torso.position.y = 0.876+0.026*absf(stride)+0.008*sin(age*3)
	torso.rotation.x = -lift*0.51
	torso.rotation.z = -stride*0.075+lift*0.54
	head.rotation.x = lerpf(head.rotation.x,-0.61 if talk or watching and not walking else (0.24 if reading else -0.03),1-exp(-dt*9))
	head.rotation.z = (0.091+0.009*hits)*sin(age*14) if talk else 0.0
	mouth.scale.y = 0.31+1.47*jaw_open
	for i in 2:
		var side := 2.0*i-1.0
		var scowl := 0.37+0.045*hits if angry else (-0.19 if talk else 0.045)
		brows[i].rotation.z = lerpf(brows[i].rotation.z,side*scowl,1-exp(-dt*18))
		brows[i].position.y = 0.088+0.045*lift+(0.008*sin(age*13) if talk else 0.0)
		legs[i].position.z = stride*side*0.142
		legs[i].position.y = 0.038+maxf(0,cos(pace)*side)*0.082 if walking else 0.038
		var raise := -0.12+stride*side*0.36
		if reading: raise = -0.86 if i else -0.38
		if talk: raise = -1.12+0.34*sin(age*10.3+side) if angry else -0.38
		if startled and i==0: raise = -2.25+(0.16+0.028*hits)*sin(age*18)
		if preparing and i==0: raise = -2.66
		arms[i].rotation.x = lerpf(arms[i].rotation.x,raise,1.0-exp(-dt*14))
		arms[i].rotation.z = side*(0.15+lift*1.87)
	sandal.visible = preparing and (reaction_length-reaction)>wind_up()*0.43
	legs[0].get_child(0).visible = not sandal.visible
	paper.rotation.x = 0.65 if reading else 0.12

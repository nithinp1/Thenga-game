## The harvest, customer and job ledger all share one yard.
extends Node3D

const GroundFruit = preload("res://scripts/ground_fruit.gd")
const Flight = preload("res://scripts/flight.gd")
const Uncle = preload("res://scripts/uncle.gd")
const Model = preload("res://art/neighbour.gd")
const Route = preload("res://scripts/route.gd")
const NUT_PAY := 50
const TRIM_PAY := 20
const BASKET_BONUS := 30
const RELAY_BONUS := 40
const MIRROR_BILL := 120
const DENT_BILL := 40
const ROOF_BILL := 50
const SHOE_TIME := 1.21
const RESPONSE_TIME := 2.83

@onready var p = $"../Climber"
@onready var yard = $"../Yard"
@onready var palm = $"../Palm"
@onready var sound = $"../Sound"
var uncle: Uncle
var flying: Array[Flight] = []
var crew: Node
var ground_fruit := GroundFruit.new()
var palms: Array = []
var all_nuts: Array[MeshInstance3D] = []
var baskets := 0
var relays := 0
var culprit := 1
var shoe_target := 1
var lost := 0
var bruised := 0
var mirrors_broken := 0
var dents := 0
var tiles := 0
var last_result := ""
var result_time := 0.0
var response_left := 0.0
var slipper: MeshInstance3D
var shoe_velocity := Vector3.ZERO
var shoe_left := 0.0
var warned := 0.0

func _ready() -> void:
	ground_fruit.setup(self)
	uncle = Uncle.new()
	uncle.name = "Customer"
	add_child(uncle)
	uncle.shout.connect(_reaction)
	uncle.flick.connect(_throw_sandal)
	p.launched.connect(_launch)
	p.picked.connect(_picked)

func set_palms(trees: Array) -> void:
	palms = trees
	for tree in palms: all_nuts.append_array(tree.nuts)

func closest(point: Vector3, unfinished:=false):
	var best
	var distance := INF
	for tree in palms:
		if unfinished and tree_done(tree): continue
		var gap: float = tree.position.distance_squared_to(point)
		if gap<distance:
			best = tree
			distance = gap
	return best

func target() -> int:
	return Route.per_palm(yard.level,crew!=null)

func goal() -> int:
	return Route.goal(yard.level,crew!=null)

func tree_done(tree) -> bool:
	return tree.delivered>=target()

# Keep the full harvest for pay. Surplus fruit cannot fill another palm's order.
func tree_progress(tree) -> int:
	return mini(tree.delivered,target())

func progress() -> int:
	var total := 0
	for tree in palms: total += tree_progress(tree)
	return total

func filled() -> bool:
	return progress()>=goal()

func trims() -> int:
	var total := 0
	for tree in palms: total += tree.dry.size()-tree.remaining()
	return total

func earnings() -> int:
	return (p.delivered-lost-bruised)*NUT_PAY + trims()*TRIM_PAY + baskets*BASKET_BONUS + relays*RELAY_BONUS

func repairs() -> int:
	return mirrors_broken*MIRROR_BILL + dents*DENT_BILL + tiles*ROOF_BILL

func pay() -> int:
	return earnings()-repairs()

func _picked(index: int, slot:=1) -> void:
	var source = crew.workers[slot].palm if crew else p.palm
	var at: Vector3 = source.nuts[index].global_position
	get_parent()._chips(at+Vector3.UP*0.128)
	if crew: crew.picked(slot,index,source.number)
	else: p.message_time = 0

func _launch(nut: MeshInstance3D, origin: Vector3, velocity: Vector3, slot:=1) -> void:
	nut.reparent(self,true)
	var flight := Flight.new(nut,origin,velocity)
	flight.sender = slot
	flying.append(flight)
	if crew: crew.thrown(slot,nut)
	else: p.message_time = 0.0

func in_basket(fruit: MeshInstance3D) -> void:
	var slot := baskets-1
	fruit.global_position = yard.basket_position+Vector3(sin(slot*2.4)*0.32,0.21+0.192*floorf(slot/6.0),cos(slot*2.4)*0.32)

# Only an intentional whistle gets a spoken reply. A collision has
# its own short, local sound on every PC and never opens a second view.
func _reaction(line: String, english: String) -> void:
	if crew and crew.room.hosting: crew.broadcast(["reaction",line,english])
	response_left = RESPONSE_TIME
	sound.respond(line,uncle.hot)

func _throw_sandal(start: Vector3) -> void:
	var who = crew.workers.get(culprit) if crew else p
	if not who or shoe_left>0 or (crew and who.down): return
	if not who.at_crown() and (not crew or who.phase!=who.Phase.YARD): return
	shoe_target = culprit
	make_shoe()
	slipper.global_position = start
	var target: Vector3 = who.eyes.global_position
	shoe_left = maxf(0.78,SHOE_TIME-0.056*uncle.escalation())
	shoe_velocity = (target-start)/shoe_left + Vector3.UP*(4.905*shoe_left)
	sound.play("swing")

func make_shoe() -> void:
	slipper = MeshInstance3D.new()
	slipper.mesh = Model.slipper()
	slipper.scale = Vector3.ONE*1.52
	add_child(slipper)

func _shoe(dt: float) -> void:
	var step := minf(shoe_left,dt)
	slipper.global_position += shoe_velocity*step+Vector3.DOWN*4.905*step*step
	shoe_velocity.y -= 9.81*step
	slipper.rotate_object_local(Vector3.RIGHT,step*16.0)
	shoe_left = maxf(0,shoe_left-step)
	if shoe_left>0: return
	var who = crew.workers.get(shoe_target) if crew else p
	var landing := slipper.global_position
	slipper.queue_free()
	slipper = null
	if not who or (crew and who.down): return
	var near := landing.distance_to(who.eyes.global_position)<0.62
	if near and not who.braced:
		sound.play("knock")
		if crew and who.phase==who.Phase.YARD: crew.stagger(who)
		else: who.chappal_hit()
	elif who.phase in [who.Phase.CLIMB,who.Phase.YARD]:
		var words := "Blocked the chappal!" if near else "Dodged!"
		if crew: crew.tell(shoe_target,words,1.1)
		else: who.say(words,1.1)

func warn(slot:=1) -> void:
	var who = crew.workers.get(slot) if crew else p
	if not who or not who.held or warned>0 or uncle.reaction>0: return
	warned = 4.1
	if crew:
		crew._play_from(slot,"whistle")
		crew.broadcast(["fx",slot,"whistle"])
	else: sound.play("whistle")
	uncle.warn()

func tick(dt: float) -> void:
	if p.phase==p.Phase.DONE: return
	uncle.jaw_open = sound.jaw_at(RESPONSE_TIME-response_left) if response_left>0 else 0.0
	var watching: bool = crew.hands_full() if crew else p.held!=null
	uncle.tick(dt,watching,p.yard_started)
	if shoe_left>0: _shoe(dt)
	warned = maxf(0.0,warned-dt)
	for i in range(flying.size()-1,-1,-1):
		flying[i].advance(dt,self)
		if flying[i].stopped:
			if flying[i].landed_safe: flying[i].fruit.set_meta("loose",true)
			flying.remove_at(i)
	present(dt)

func present(dt: float) -> void:
	result_time = maxf(0.0,result_time-dt)
	response_left = maxf(0.0,response_left-dt)

func rebound(fruit: MeshInstance3D, speed: float) -> void:
	var point := fruit.global_position
	sound.rebound(speed)
	if crew: crew.room.send_all(["event",crew.epoch,["hop",point,speed]],crew.room.LIVE)

# The host and guests use the same table so one impact plays exactly once.
const IMPACT_SOUNDS := {
	"mirror":"glass", "scooter":"clang", "roof":"clang", "well":"clang",
	"uncle":"knock", "teammate":"knock", "basket":"basket",
	"outside":"hmm", "chickens":"cluck", "yard":"thud"
}

func play_impact(kind: String) -> void:
	# Use just the supplied clip on a player hit. Keep a physical knock
	# for players who switch the voice or meme reactions off.
	if kind in ["teammate","body"]:
		response_left = 0.0
		if not sound.memes or (kind=="body" and not sound.voices):
			sound.play("knock")
		elif kind=="teammate": sound.meme("faaah")
		else: sound.damage()
		return
	sound.play(IMPACT_SOUNDS.get(kind,"thud"))
	if kind in ["uncle","mirror","scooter","roof","well"]:
		response_left = 0.0
		sound.damage()

## Resolve the first impact only. Later bounces are purely physical.
func impact(kind: String, at: Vector3, index:=-1, slot:=1, fruit: MeshInstance3D=null) -> void:
	var before := pay()
	var was_full := filled()
	# The coconut remembers where it grew through every pass and pickup.
	var source: int = fruit.get_meta("tree",0) if fruit else p.palm.number
	palms[source].delivered += 1
	p.delivered += 1
	if fruit and fruit.get_meta("relay",false) and kind in ["basket","yard","mirror","scooter"]:
		relays += 1
	match kind:
		"mirror":
			mirrors_broken += 1
			yard.mirrors[index].visible = false
			get_parent()._chips(at,Color("c3f6ff"))
			uncle.property_hit()
			last_result = "Mirror broken"
		"scooter":
			dents += 1
			uncle.property_hit()
			last_result = "Scooter dent"
		"body":
			bruised += 1
			get_parent()._chips(at,Color("ffcc58"))
			last_result = "Hit "+str(fruit.get_meta("victim","a mate"))+"!" if fruit else "Body hit!"
		"teammate":
			bruised += 1
			get_parent()._chips(at,Color("ffcc58"))
			last_result = "Knocked out "+str(fruit.get_meta("victim","a mate"))+"!" if fruit else "Knockout!"
		"uncle":
			culprit = slot
			bruised += 1
			uncle.bonk()
			get_parent()._chips(at,Color("ffcd38"))
			last_result = "Bonk!   ×%d"%uncle.hits
		"basket":
			baskets += 1
			last_result = "In the basket!"
		"roof", "well":
			tiles += 1
			lost += 1
			uncle.react()
			last_result = "Broken tile"
		"outside":
			lost += 1
			last_result = "Over the wall"
			uncle.react(1.1)
		"chickens":
			bruised += 1
			yard.hen_scare = 1.5
			last_result = "Feathers flying!"
		_:
			get_parent()._chips(at,Color("cd8853"))
			last_result = "Safe landing"
	play_impact(kind)
	var change := pay()-before
	if change==0:
		last_result += "   No pay"
	else:
		last_result += "   %s₹%d"%["+" if change>0 else "−",absi(change)]
	result_time = 1.58
	if not was_full and filled(): sound.play("ready")
	if crew: crew.scored(slot,kind,at)

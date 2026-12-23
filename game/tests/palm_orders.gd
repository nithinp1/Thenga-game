## Regression for a player returning to the ground after just one palm.
extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _land(tree, harvest) -> void:
	var fruit = tree.detach(tree.delivered,harvest)
	fruit.global_position = tree.position+Vector3(1.3,0.13,0)
	fruit.set_meta("loose",true)
	harvest.impact("yard",fruit.global_position,-1,1,fruit)

func _run() -> void:
	for first in [0,1]:
		var game = load("res://main.tscn").instantiate()
		root.add_child(game)
		current_scene = game
		var p = game.player
		var h = game.harvest
		var a = game.palms[first]
		var b = game.palms[1-first]
		p.enter_yard()
		check(h.target()==3 and h.goal()==6,"Mango Court needs three per palm")
		for i in a.nuts.size(): _land(a,h)
		game.advance(0.05,0,0,false)
		game._settle()
		check(p.phase==p.Phase.YARD and game.bill_wait==0,"No bill after clearing one tree")
		check(h.tree_done(a) and not h.tree_done(b),"Only the harvested tree is complete")
		check(h.progress()==3 and h.pay()==9*h.NUT_PAY,"Surplus pays without filling the other order")
		check(h.closest(p.ground,true)==b,"F can find the unfinished palm")
		for i in h.target()-1: _land(b,h)
		check(h.progress()==5 and not game.can_settle(),"One short on the second tree")
		_land(b,h)
		check(h.filled() and game.can_settle(),"Both targets unlock the bill")
		game._settle()
		check(p.phase==p.Phase.DONE and p.delivered==12,"The receipt includes the extra fruit")
		game.queue_free()
		await process_frame
	print("THENGA harvest orders   %d checks   %d failed"%[checks,failures])
	quit(1 if failures else 0)

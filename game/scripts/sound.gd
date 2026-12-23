extends Node

const Lines = preload("res://audio/voices/lines.gd")
const LEVELS := {"step":-15,"cut":-7,"slip":-13,"grip":-12,"ready":-19,"rustle":-15,"swing":-11,"thud":-10,"win":-14,
	"pluck":-12,"toss":-13,"knock":-8,"glass":-11,"clang":-11,"basket":-13,
	"hmm":-12,"yelp":-12,"whistle":-15,"cluck":-13,"pour":-11,
	"squirrel":-18,"gust":-16,"rebound":-17}
const DAMAGE_SOUND = preload("res://audio/vasu-sound-hit.mp3")
const KNOCKOUT_SOUND = preload("res://audio/faaah.mp3")
const REACTION_GAP_MS := 250
const REACTIONS := {"faaah":-6.0,"wow":-12.0,"damage":-3.0,"violin":-13.5}
var quiet_until := 0
var memes := true
var reaction_player: AudioStreamPlayer
var reactions := {}
var effects := {}
var bees: AudioStreamPlayer
var squirrel_close := false
var gust_close := false
var speech: AudioStreamPlayer
var mouth_shapes := ""
var voices := true
var muted := false
var silent_test := DisplayServer.get_name()=="headless"

func _player(clip: String, volume: float, loop := false) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	var stream: AudioStreamWAV = load("res://audio/"+clip+".wav")
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length()*stream.mix_rate)
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	if loop and not silent_test: player.play()
	return player

func _ready() -> void:
	reaction_player = AudioStreamPlayer.new()
	add_child(reaction_player)
	reaction_player.finished.connect(_rest)
	for clip in REACTIONS:
		match clip:
			"damage": reactions[clip] = DAMAGE_SOUND
			"faaah": reactions[clip] = KNOCKOUT_SOUND
			_: reactions[clip] = load("res://audio/"+clip+".wav")
	speech = AudioStreamPlayer.new()
	speech.volume_db = -5.5
	add_child(speech)
	_player("yard",-23,true)
	var yard = get_node_or_null("../Yard")
	if yard and yard.level_id==yard.Route.Stop.MONSOON: _player("monsoon",-25,true)
	bees = _player("bees",-80,true)
	for clip in LEVELS:
		effects[clip] = _player(clip,LEVELS[clip])

func _rest() -> void:
	quiet_until = Time.get_ticks_msec()+REACTION_GAP_MS

# One reaction at a time. A knockout takes priority, even over Vasu.
# Skip duplicates instead of queuing shouts long after the impact.
func meme(clip: String) -> void:
	if silent_test or muted or not memes or not reactions.has(clip): return
	if clip=="faaah":
		if reaction_player.playing and reaction_player.stream==KNOCKOUT_SOUND: return
		reaction_player.stop()
	elif reaction_player.playing or Time.get_ticks_msec()<quiet_until:
		return
	if clip in ["faaah","damage"]:
		speech.stop()
		mouth_shapes = ""
	elif speech.playing: return
	reaction_player.stream = reactions[clip]
	reaction_player.volume_db = REACTIONS[clip]
	reaction_player.play()

func damage() -> void:
	if voices: meme("damage")

func toggle_memes() -> void:
	memes = not memes
	if not memes: reaction_player.stop()

func update_bees(height: float, angle: float, slipped: bool) -> void:
	var proximity := exp(-0.66*pow(height-3.59,2.0)-0.36*pow(angle,2.0))
	bees.volume_db = -13.0 if slipped else maxf(-80.0,linear_to_db(proximity)-20.0)

func update_hazards(worker) -> void:
	if worker.palm.threat==worker.Route.Threat.HIVE:
		update_bees(worker.height,worker.angle,worker.phase==worker.Phase.SLIP)
	else:
		bees.volume_db = -80.0
	var gust: bool = worker.gust_risk() and worker.palm.gust_in()<worker.palm.GUST_WARNING
	var animal: bool = worker.squirrel_risk()
	if gust and not gust_close: play("gust")
	elif animal and not squirrel_close: play("squirrel")
	gust_close = gust
	squirrel_close = animal

func rebound(speed: float) -> void:
	if silent_test or muted: return
	var tap: AudioStreamPlayer = effects["rebound"]
	if tap.playing: return
	tap.volume_db = LEVELS["rebound"]+linear_to_db(clampf(speed/5.0,0.18,1.0))
	tap.pitch_scale = 1.2-0.05*minf(speed,7.0)
	tap.play()

func mode_label() -> String:
	if muted: return "Muted"
	return "All audio" if voices else "Effects only"

func toggle() -> void:
	# All audio -> effects only -> muted -> all audio.
	if muted:
		muted = false
		voices = true
	elif voices:
		voices = false
		speech.stop()
		if reaction_player.stream==reactions["damage"]: reaction_player.stop()
	else:
		muted = true
		reaction_player.stop()
	AudioServer.set_bus_mute(0,muted)

func respond(line: String, hot: bool) -> void:
	if reaction_player.playing or Time.get_ticks_msec()<quiet_until: return
	var key: String = ("babu_" if hot else "sasi_")+Lines.CUES.get(line,"")
	mouth_shapes = Lines.MOUTH.get(key,"")
	if mouth_shapes.is_empty():
		play("yelp" if hot else "hmm")
		return
	speech.stream = load("res://audio/voices/"+key+".wav")
	if voices and not muted and not silent_test:
		speech.play()

func jaw_at(seconds: float) -> float:
	var frame := floori(seconds*30)
	if frame<0 or frame>=mouth_shapes.length(): return 0.0
	return float(mouth_shapes.unicode_at(frame)-48)/9.0

func _exit_tree() -> void:
	for player in get_children():
		player.stop()

## A mate's own movement should come from their body in the yard.
func play_near(clip: String, actor: Node3D) -> void:
	if silent_test or not effects.has(clip): return
	var source := AudioStreamPlayer3D.new()
	source.stream = effects[clip].stream
	source.pitch_scale = randf_range(0.94,1.06)
	source.volume_db = LEVELS[clip]
	var quiet := clip in ["step","grip"]
	source.unit_size = 2.2 if quiet else 5.6
	source.max_distance = 12.0 if quiet else 26.0
	source.max_db = LEVELS[clip]
	source.panning_strength = 0.9
	actor.add_child(source)
	source.finished.connect(source.queue_free)
	source.play()

func play(clip: String) -> void:
	if silent_test or not effects.has(clip):
		return
	var player: AudioStreamPlayer = effects[clip]
	if clip not in ["win","ready"]:
		player.pitch_scale = randf_range(0.93,1.07)
	player.play()

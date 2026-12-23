## Push-to-talk. No microphone stream exists until a player opts in and holds V.
## Audio uses a separate, lossy ENet channel, never the gameplay command queue.
extends Node

const RATE := 16000
const SAMPLES := 320
const PACKET_BYTES := SAMPLES*2
const CHUNK_SECONDS := 0.020
const BUS := "ThengaCrewMic"
var team
var room
var mic: AudioStreamPlayer
var capture: AudioEffectCapture
var speakers := {}
var live := {}
var queues := {}
var transmitting := false
var input_frames := 0
var level := 0.0
var quiet_seconds := 0.0
var received_frames := 0
var played_frames := 0
var sent_frames := 0
var peak := 0.0

func setup(shift) -> void:
	team = shift
	room = shift.room

func add_speaker(id: int, actor) -> void:
	var output := AudioStreamPlayer3D.new()
	output.name = "Voice%d"%id
	output.unit_size = 5.0
	output.max_distance = 23.0
	output.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	output.max_db = 1.0
	output.panning_strength = 0.82
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = RATE
	generator.buffer_length = 0.255
	output.stream = generator
	actor.eyes.add_child(output)
	speakers[id] = output
	queues[id] = []

func remove_speaker(id: int) -> void:
	if speakers.has(id):
		speakers[id].stop()
		speakers[id].queue_free()
	speakers.erase(id)
	live.erase(id)
	queues.erase(id)

func speaking(id: int) -> bool:
	if id==room.local_id: return transmitting
	return live.get(id,0.0)>0.0 and not room.silenced.has(id)

func _prepare() -> void:
	if mic: return
	AudioServer.add_bus()
	var index := AudioServer.bus_count-1
	AudioServer.set_bus_name(index,BUS)
	capture = AudioEffectCapture.new()
	capture.buffer_length = 0.20
	AudioServer.add_bus_effect(index,capture)
	# Never monitor the local microphone through the speakers.
	AudioServer.set_bus_mute(index,true)
	mic = AudioStreamPlayer.new()
	mic.bus = BUS
	add_child(mic)

func start_talking() -> void:
	if transmitting or team.job.automated or not room.talk_enabled or not room.connected: return
	_prepare()
	mic.stream = AudioStreamMicrophone.new()
	capture.clear_buffer()
	input_frames = maxi(1,roundi(AudioServer.get_mix_rate()*CHUNK_SECONDS))
	mic.play()
	transmitting = true
	level = 0.0
	quiet_seconds = 0.0

func stop_talking() -> void:
	if mic and is_instance_valid(mic):
		mic.stop()
		mic.stream = null
		capture.clear_buffer()
	transmitting = false
	level = 0.0
	quiet_seconds = 0.0

## Average samples while reducing to 16 kHz mono. Each packet is 20 ms.
func encode(frames: PackedVector2Array) -> PackedByteArray:
	var packet := PackedByteArray()
	packet.resize(PACKET_BYTES)
	var previous := 0
	var maximum := 0.0
	for i in SAMPLES:
		var limit := floori((i+1)*float(frames.size())/SAMPLES)
		var mono := 0.0
		for j in range(previous,limit): mono += (frames[j].x+frames[j].y)*0.5
		mono /= maxf(1,limit-previous)
		previous = limit
		maximum = maxf(maximum,absf(mono))
		packet.encode_s16(i*2,roundi(clampf(mono*1.4,-1,1)*32767.0))
	level = maxf(maximum,level*0.82)
	return packet

func _send(packet: PackedByteArray) -> void:
	if room.hosting:
		room.send_all(["voice",team.epoch,1,packet],room.SPEECH)
	else: room.send_host(["voice",team.epoch,packet],room.SPEECH)
	sent_frames += 1

func receive(from: int, data: Array) -> void:
	if room.hosting:
		if data.size()!=3: return
	else:
		if data.size()!=4 or not data[2] is int: return
		from = data[2]
	if not speakers.has(from): return
	var packet = data.back()
	if not packet is PackedByteArray or packet.size()!=PACKET_BYTES: return
	if room.hosting: room.send_all(["voice",team.epoch,from,packet],room.SPEECH,from)
	if room.silenced.has(from): return
	received_frames += 1
	live[from] = 0.27
	if queues[from].size()>6: queues[from].pop_front()
	queues[from].append(packet)

func _decode(bytes: PackedByteArray) -> PackedVector2Array:
	var buffer := PackedVector2Array()
	buffer.resize(SAMPLES)
	for i in SAMPLES:
		var sample := float(bytes.decode_s16(i*2))/32768.0
		peak = maxf(peak,absf(sample))
		buffer[i] = Vector2(sample,sample)
	return buffer

func tick(dt: float) -> void:
	if transmitting:
		if not Input.is_physical_key_pressed(KEY_V) or not room.talk_enabled or team.done:
			stop_talking()
		elif input_frames>0:
			quiet_seconds += dt
			for i in 5:
				if not capture.can_get_buffer(input_frames): break
				var packet := encode(capture.get_buffer(input_frames))
				if level>0.003: quiet_seconds = 0.0
				if quiet_seconds<0.35: _send(packet)
			if quiet_seconds>0.35: level = 0
	for id in speakers:
		var output: AudioStreamPlayer3D = speakers[id]
		live[id] = maxf(0.0,live.get(id,0.0)-dt)
		if not speaking(id):
			if output.playing: output.stop()
			queues[id].clear()
			continue
		if not output.playing:
			if queues[id].size()<2: continue
			output.play()
		var playback := output.get_stream_playback() as AudioStreamGeneratorPlayback
		if not playback: continue
		while not queues[id].is_empty() and playback.can_push_buffer(SAMPLES):
			playback.push_buffer(_decode(queues[id].pop_front()))
			played_frames += 1

func _exit_tree() -> void:
	stop_talking()
	for output in speakers.values():
		if is_instance_valid(output): output.stop()
	var index := AudioServer.get_bus_index(BUS)
	if index>=1 and mic: AudioServer.remove_bus(index)

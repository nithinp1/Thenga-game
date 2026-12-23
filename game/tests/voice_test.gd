## Exercise the capture bus with synthetic audio. Never open a microphone.
extends SceneTree
const Voice = preload("res://crew/voice.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func verify(ok: bool, line: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(line)

func _run() -> void:
	var voice := Voice.new()
	root.add_child(voice)
	verify(voice.mic==null and not voice.transmitting,"Silent on join")
	voice._prepare()
	var bus := AudioServer.get_bus_index(Voice.BUS)
	verify(bus>0 and AudioServer.is_bus_mute(bus),"No local feedback")
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 48000
	tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tone.loop_end = 4800
	var raw := PackedByteArray()
	raw.resize(9600)
	for i in 4800:
		raw.encode_s16(i*2,roundi(12400*sin(TAU*440*i/tone.mix_rate)))
	tone.data = raw
	voice.mic.stream = tone
	voice.mic.play()
	var size := roundi(AudioServer.get_mix_rate()*Voice.CHUNK_SECONDS)
	var deadline := Time.get_ticks_msec()+1200
	var audible := false
	var packets := 0
	while Time.get_ticks_msec()<deadline and packets<4:
		await process_frame
		while voice.capture.can_get_buffer(size):
			var packet := voice.encode(voice.capture.get_buffer(size))
			packets += 1
			verify(packet.size()==640,"20 ms of mono sound")
			var played := voice._decode(packet)
			verify(played.size()==320 and played[12].x==played[12].y,"One mono voice centred before spatial playback")
			if voice.level>0.27 and voice.peak>0.38: audible = true
	verify(packets>=2,"The capture effect receives mixed sound")
	verify(audible,"Tone survives the muted input bus, resampling and playback")
	voice.stop_talking()
	verify(not voice.mic.playing and voice.mic.stream==null and voice.level==0.0,"Release V disconnects the stream")
	voice.queue_free()
	await create_timer(0.24).timeout
	verify(AudioServer.get_bus_index(Voice.BUS)==-1,"No dangling mic bus")
	print("THENGA voice   %d checks   %d failed"%[checks,failures])
	quit(1 if failures else 0)

extends Node
class_name SoundManager

const SAMPLE_RATE: int = 22050

var is_muted: bool = false

var _ambience_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _heartbeat_player: AudioStreamPlayer
var _heartbeat_timer: Timer
var _heartbeat_interval: float = 0.42

var _wav_tick: AudioStreamWAV
var _wav_cock: AudioStreamWAV
var _wav_dry_fire: AudioStreamWAV
var _wav_gunshot: AudioStreamWAV
var _wav_reload: AudioStreamWAV
var _wav_heartbeat: AudioStreamWAV
var _wav_card: AudioStreamWAV
var _wav_ambience: AudioStreamWAV
var _wav_death_shock: AudioStreamWAV
var _wav_cylinder_open: AudioStreamWAV
var _wav_shell_drop: AudioStreamWAV
var _wav_bullet_insert: AudioStreamWAV
var _wav_cylinder_close: AudioStreamWAV


func _ready() -> void:
	_generate_all_streams()
	_setup_players()
	start_ambience()


func _setup_players() -> void:
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_sfx_players.append(p)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.stream = _wav_ambience
	_ambience_player.volume_db = -21.0
	add_child(_ambience_player)

	_heartbeat_player = AudioStreamPlayer.new()
	_heartbeat_player.name = "HeartbeatPlayer"
	_heartbeat_player.stream = _wav_heartbeat
	_heartbeat_player.volume_db = -4.0
	add_child(_heartbeat_player)

	_heartbeat_timer = Timer.new()
	_heartbeat_timer.one_shot = false
	_heartbeat_timer.timeout.connect(_on_heartbeat_tick)
	add_child(_heartbeat_timer)


func set_muted(muted: bool) -> void:
	is_muted = muted
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, is_muted)


func toggle_mute() -> bool:
	set_muted(not is_muted)
	return is_muted


func start_ambience() -> void:
	if _ambience_player and not _ambience_player.playing:
		_ambience_player.play()


func _play_stream(stream: AudioStreamWAV, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if is_muted or stream == null or _sfx_players.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()


func play_cylinder_spin(duration: float = 1.15) -> void:
	# Schedule decelerating metallic ratchet ticks matching the quartic cylinder spin
	var total_ticks: int = 16
	for i in range(total_ticks):
		var u: float = float(i) / float(total_ticks)
		# Inverse ease-out spacing: fast ticks at start, slowing down near the end
		var delay: float = duration * (1.0 - pow(1.0 - u, 2.4))
		var pitch: float = lerpf(1.18, 0.88, u)
		var vol: float = lerpf(-7.0, -11.0, u)
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			_play_stream(_wav_tick, vol, pitch)
		)


func play_hammer_cock() -> void:
	_play_stream(_wav_cock, -4.0, 1.0)


func play_dry_fire() -> void:
	_play_stream(_wav_dry_fire, -1.0, randf_range(0.96, 1.04))


func play_gunshot() -> void:
	_play_stream(_wav_gunshot, 2.5, randf_range(0.95, 1.05))


func play_reload() -> void:
	_play_stream(_wav_reload, -5.0, 1.0)


func play_card_use() -> void:
	_play_stream(_wav_card, -6.0, 1.0)


func play_death_shock() -> void:
	_play_stream(_wav_death_shock, 1.5, 1.0)


func play_cylinder_open() -> void:
	_play_stream(_wav_cylinder_open, -3.5, randf_range(0.97, 1.03))


func play_shell_drop() -> void:
	_play_stream(_wav_shell_drop, -4.5, randf_range(0.95, 1.06))


func play_bullet_insert(pitch_scale: float = 1.0) -> void:
	_play_stream(_wav_bullet_insert, -2.5, pitch_scale)


func play_cylinder_close() -> void:
	_play_stream(_wav_cylinder_close, -1.5, 1.0)


func start_heartbeat() -> void:
	if is_muted:
		return
	_heartbeat_interval = 0.36
	_heartbeat_timer.wait_time = _heartbeat_interval
	_on_heartbeat_tick()
	_heartbeat_timer.start()


func stop_heartbeat() -> void:
	if _heartbeat_timer:
		_heartbeat_timer.stop()


func _on_heartbeat_tick() -> void:
	if is_muted:
		return
	if _heartbeat_player:
		_heartbeat_player.play()
	# Gently accelerate heartbeat during tension pause
	_heartbeat_interval = maxf(0.24, _heartbeat_interval * 0.88)
	_heartbeat_timer.wait_time = _heartbeat_interval


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s: int = clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = s & 0xFF
		bytes[i * 2 + 1] = (s >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _generate_all_streams() -> void:
	_wav_tick = _synth_metal_tick()
	_wav_cock = _synth_hammer_cock()
	_wav_dry_fire = _synth_dry_fire()
	_wav_gunshot = _synth_gunshot()
	_wav_reload = _synth_reload()
	_wav_heartbeat = _synth_heartbeat()
	_wav_card = _synth_card_snap()
	_wav_ambience = _synth_bar_ambience()
	_wav_death_shock = _synth_death_shock()
	_wav_cylinder_open = _synth_cylinder_open()
	_wav_shell_drop = _synth_shell_drop()
	_wav_bullet_insert = _synth_bullet_insert()
	_wav_cylinder_close = _synth_cylinder_close()


func _synth_metal_tick() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.032)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 145.0)
		var tone: float = sin(TAU * 2850.0 * t) * 0.55 + sin(TAU * 4320.0 * t) * 0.30 + randf_range(-0.4, 0.4) * 0.35
		buf[i] = clampf(tone * env * 0.75, -1.0, 1.0)
	return _make_wav(buf)


func _synth_hammer_cock() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.14)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		# First latch click at t=0.0
		var env1: float = exp(-t * 95.0)
		s += (sin(TAU * 1650.0 * t) * 0.5 + randf_range(-0.5, 0.5) * 0.4) * env1 * 0.65
		# Second sharper lock click at t=0.055
		if t >= 0.055:
			var t2: float = t - 0.055
			var env2: float = exp(-t2 * 120.0)
			s += (sin(TAU * 2400.0 * t2) * 0.55 + sin(TAU * 3650.0 * t2) * 0.25 + randf_range(-0.4, 0.4) * 0.3) * env2 * 0.85
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_wav(buf)


func _synth_dry_fire() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.11)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env_snap: float = exp(-t * 110.0)
		var env_ring: float = exp(-t * 36.0)
		var snap: float = (randf_range(-1.0, 1.0) * 0.55 + sin(TAU * 1920.0 * t) * 0.45) * env_snap
		var ring: float = (sin(TAU * 980.0 * t) * 0.35 + sin(TAU * 3100.0 * t) * 0.20) * env_ring
		buf[i] = clampf((snap + ring * 0.45) * 0.92, -1.0, 1.0)
	return _make_wav(buf)


func _synth_gunshot() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.95)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var white: float = randf_range(-1.0, 1.0)
		# Initial explosive crack + punchy low-end boom
		var crack_env: float = exp(-t * 38.0)
		var boom_freq: float = lerpf(155.0, 38.0, minf(1.0, t * 8.0))
		var boom: float = sin(TAU * boom_freq * t) * exp(-t * 14.0) * 0.95
		# Room reverb tail (low-pass filtered decaying noise)
		lp = lp * 0.86 + white * 0.14
		var tail_env: float = exp(-t * 4.2) * 0.55
		var raw: float = white * crack_env * 0.95 + boom + lp * tail_env
		# Soft clip saturation for punchy revolver bang
		buf[i] = tanh(raw * 1.45)
	return _make_wav(buf)


func _synth_reload() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.28)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		# Brass slide-in metallic chime
		var env1: float = exp(-t * 28.0)
		s += (sin(TAU * 1350.0 * t) * 0.35 + sin(TAU * 2700.0 * t) * 0.25) * env1 * 0.5
		# Cylinder snap-shut click at t=0.14
		if t >= 0.14:
			var t2: float = t - 0.14
			var env2: float = exp(-t2 * 85.0)
			s += (sin(TAU * 1100.0 * t2) * 0.45 + randf_range(-0.6, 0.6) * 0.45) * env2 * 0.85
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_wav(buf)


func _synth_heartbeat() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.28)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		# "Lub" thump
		var env1: float = sin(minf(PI, t / 0.095 * PI)) * exp(-t * 16.0)
		s += sin(TAU * 58.0 * t) * env1 * 0.95
		# "Dub" thump at t=0.115
		if t >= 0.115:
			var t2: float = t - 0.115
			var env2: float = sin(minf(PI, t2 / 0.085 * PI)) * exp(-t2 * 18.0)
			s += sin(TAU * 46.0 * t2) * env2 * 0.72
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_wav(buf)


func _synth_card_snap() -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * 0.09)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		lp = lp * 0.65 + randf_range(-1.0, 1.0) * 0.35
		var env: float = exp(-t * 48.0)
		buf[i] = clampf((lp * 0.8 + sin(TAU * 720.0 * t) * 0.2) * env * 0.75, -1.0, 1.0)
	return _make_wav(buf)


func _synth_bar_ambience() -> AudioStreamWAV:
	# 3-second seamless soft rain + dim bar room low murmur
	var count: int = SAMPLE_RATE * 3
	var buf := PackedFloat32Array()
	buf.resize(count)
	var brown: float = 0.0
	var rain_lp: float = 0.0
	for i in range(count):
		var white: float = randf_range(-1.0, 1.0)
		brown = clampf(brown * 0.985 + white * 0.045, -1.0, 1.0)
		rain_lp = rain_lp * 0.72 + white * 0.28
		var sample: float = brown * 0.55 + rain_lp * 0.14
		# Smooth crossfade at loop edges to avoid clicks
		var fade: float = 1.0
		if i < 1200:
			fade = float(i) / 1200.0
		elif i > count - 1200:
			fade = float(count - i) / 1200.0
		buf[i] = clampf(sample * fade * 0.55, -1.0, 1.0)
	return _make_wav(buf, true)


func _synth_death_shock() -> AudioStreamWAV:
	# Heavy muffled low-frequency impact + eerie decaying ear-ringing (tinnitus)
	var count: int = int(SAMPLE_RATE * 1.65)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var white: float = randf_range(-1.0, 1.0)
		lp = lp * 0.94 + white * 0.06
		var sub_boom: float = sin(TAU * lerpf(92.0, 28.0, minf(1.0, t * 4.5)) * t) * exp(-t * 5.2) * 0.92
		var muffle_noise: float = lp * exp(-t * 3.4) * 0.65
		# Smooth tinnitus fade-in after 0.08s, decaying gently over 1.5s
		var ring_attack: float = clampf((t - 0.06) / 0.14, 0.0, 1.0)
		var ring_env: float = ring_attack * exp(-t * 1.55) * 0.22
		var ring: float = (sin(TAU * 3380.0 * t) * 0.72 + sin(TAU * 3405.0 * t) * 0.28) * ring_env
		buf[i] = tanh((sub_boom + muffle_noise + ring) * 1.25)
	return _make_wav(buf)


func _synth_cylinder_open() -> AudioStreamWAV:
	# Crisp latch release + metallic crane swing click (0.08s)
	var count: int = int(SAMPLE_RATE * 0.08)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env1: float = exp(-t * 140.0)
		var s: float = (sin(TAU * 2250.0 * t) * 0.45 + randf_range(-0.6, 0.6) * 0.45) * env1 * 0.8
		if t >= 0.032:
			var t2: float = t - 0.032
			var env2: float = exp(-t2 * 95.0)
			s += (sin(TAU * 1580.0 * t2) * 0.5 + sin(TAU * 3120.0 * t2) * 0.25) * env2 * 0.7
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_wav(buf)


func _synth_shell_drop() -> AudioStreamWAV:
	# Resonant brass casing double-bounce metallic clink (0.22s)
	var count: int = int(SAMPLE_RATE * 0.22)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		var env1: float = exp(-t * 48.0)
		s += (sin(TAU * 3800.0 * t) * 0.45 + sin(TAU * 5400.0 * t) * 0.35 + sin(TAU * 7100.0 * t) * 0.20) * env1 * 0.65
		if t >= 0.095:
			var t2: float = t - 0.095
			var env2: float = exp(-t2 * 62.0)
			s += (sin(TAU * 3920.0 * t2) * 0.45 + sin(TAU * 5560.0 * t2) * 0.32 + sin(TAU * 7250.0 * t2) * 0.18) * env2 * 0.42
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_wav(buf)


func _synth_bullet_insert() -> AudioStreamWAV:
	# Tight crisp metallic "tık" cartridge seat (0.09s)
	var count: int = int(SAMPLE_RATE * 0.09)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env_slide: float = exp(-t * 58.0)
		var s: float = (sin(TAU * 1720.0 * t) * 0.38 + sin(TAU * 3420.0 * t) * 0.28) * env_slide * 0.45
		if t >= 0.025:
			var t2: float = t - 0.025
			var env_click: float = exp(-t2 * 135.0)
			s += (sin(TAU * 2450.0 * t2) * 0.55 + randf_range(-0.5, 0.5) * 0.4) * env_click * 0.85
		buf[i] = clampf(s, -1.0, 1.0)
	return _make_wav(buf)


func _synth_cylinder_close() -> AudioStreamWAV:
	# Heavy steel "KLAK" cylinder lock snap (0.14s)
	var count: int = int(SAMPLE_RATE * 0.14)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env_body: float = exp(-t * 68.0)
		var env_snap: float = exp(-t * 145.0)
		var body: float = (sin(TAU * 310.0 * t) * 0.55 + sin(TAU * 920.0 * t) * 0.40) * env_body
		var snap: float = (randf_range(-1.0, 1.0) * 0.55 + sin(TAU * 2180.0 * t) * 0.45) * env_snap
		buf[i] = clampf(tanh((body * 0.85 + snap * 0.90) * 1.2), -1.0, 1.0)
	return _make_wav(buf)

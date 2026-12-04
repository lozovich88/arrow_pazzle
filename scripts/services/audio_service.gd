class_name AudioService
extends Node

const SETTINGS_PATH := "user://audio_settings.cfg"
const MIX_RATE := 22050

var sound_enabled: bool = true
var vibration_enabled: bool = true

var _player: AudioStreamPlayer
var _playback: AudioStreamPlaybackPolyphonic
var _tap: AudioStreamWAV
var _remove: AudioStreamWAV
var _error: AudioStreamWAV
var _win: AudioStreamWAV


func _ready() -> void:
	_tap = _sequence([1680.0], 0.04, 0.22, 28.0)
	_remove = _sequence([523.0, 784.0], 0.09, 0.28, 7.0)
	_error = _sequence([196.0, 146.0], 0.08, 0.32, 6.0)
	_win = _sequence([523.0, 659.0, 784.0], 0.1, 0.3, 5.0)
	var polyphonic := AudioStreamPolyphonic.new()
	polyphonic.polyphony = 6
	_player = AudioStreamPlayer.new()
	_player.stream = polyphonic
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamPlaybackPolyphonic


func play_tap() -> void:
	_play(_tap)
	vibrate(12)


func play_remove() -> void:
	_play(_remove)
	vibrate(24)


func play_error() -> void:
	_play(_error)
	vibrate(40)


func play_win() -> void:
	_play(_win)
	vibrate(32)


func vibrate(duration_ms: int) -> void:
	if not vibration_enabled:
		return
	Input.vibrate_handheld(duration_ms)


func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	save_to(SETTINGS_PATH)


func set_vibration_enabled(enabled: bool) -> void:
	vibration_enabled = enabled
	save_to(SETTINGS_PATH)


func save_to(path: String) -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "sound", sound_enabled)
	config.set_value("audio", "vibration", vibration_enabled)
	config.save(path)


func load_from(path: String) -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		sound_enabled = true
		vibration_enabled = true
		return
	sound_enabled = bool(config.get_value("audio", "sound", true))
	vibration_enabled = bool(config.get_value("audio", "vibration", true))


func _play(stream: AudioStreamWAV) -> void:
	if not sound_enabled:
		return
	if _playback == null and _player != null and _player.playing:
		_playback = _player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if _playback == null:
		return
	_playback.play_stream(stream)


func _sequence(
	frequencies: Array,
	note_seconds: float,
	volume: float,
	decay: float
) -> AudioStreamWAV:
	var note_count := maxi(int(float(MIX_RATE) * note_seconds), 1)
	var data := PackedByteArray()
	data.resize(frequencies.size() * note_count * 2)
	var offset := 0
	for frequency in frequencies:
		var hz := float(frequency)
		for index in note_count:
			var time := float(index) / float(MIX_RATE)
			var envelope := exp(-time * decay)
			var sample := sin(TAU * hz * time) * envelope * volume
			data.encode_s16(offset, int(clampf(sample, -1.0, 1.0) * 32767.0))
			offset += 2
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream

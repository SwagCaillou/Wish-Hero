extends Node
## Plays sounds. Names ending in _1, _2 are different takes: asking for "hit"
## picks one, never the same one twice in a row.

## The first folder holds sounds from packs that can't be shared.
const FOLDERS := ["res://assets/private/sounds/", "res://assets/sounds/"]
const VOICES := 12

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
const MUSIC := "res://assets/private/music/"
const MUSIC_VOLUME := -9.0

var _music := AudioStreamPlayer.new()
var _track := ""
## Where each track was left, so the map's music picks up again after a battle.
var _places := {}
var _found := {}
var _last := {}


func _ready() -> void:
	add_child(_music)
	_music.finished.connect(func() -> void: _start(_track, 0.0))
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	AudioServer.set_bus_mute(0, not Progress.sound_on)


func play(sound: String, volume_db := 0.0, pitch := 0.0) -> void:
	var takes := _takes(sound)
	if takes.is_empty():
		return
	var take: String = takes[0]
	if takes.size() > 1:
		takes.erase(_last.get(sound, ""))
		take = takes.pick_random()
	_last[sound] = take
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = load(take)
	voice.volume_db = volume_db
	# A slightly different pitch each time keeps repeated sounds from grating.
	voice.pitch_scale = pitch if pitch > 0.0 else randf_range(0.93, 1.07)
	voice.play()


## Every recording of a sound: "hit", or "hit_1", "hit_2" and so on.
func _takes(sound: String) -> Array:
	if not _found.has(sound):
		_found[sound] = []
		for folder: String in FOLDERS:
			for ending: String in ["", "_1", "_2", "_3", "_4"]:
				if ResourceLoader.exists(folder + sound + ending + ".wav"):
					_found[sound].append(folder + sound + ending + ".wav")
			if not _found[sound].is_empty():
				break
	return _found[sound].duplicate()


## Changes the music with a short fade. Does nothing if it's already playing.
func music(track: String) -> void:
	if track == _track:
		return
	if _music.playing and not _music.stream.resource_path.ends_with("_intro.ogg"):
		_places[_track] = _music.get_playback_position()
	_track = track
	var fade := create_tween()
	fade.tween_property(_music, "volume_db", -40.0, 0.35 if _music.playing else 0.01)
	fade.tween_callback(func() -> void:
		_music.stop()
		if track != _track:
			return
		_music.volume_db = MUSIC_VOLUME
		var intro := MUSIC + track + "_intro.ogg"
		if ResourceLoader.exists(intro) and (track != "map" or not _places.has(track)):
			_music.stream = load(intro)
			_music.play()
		else:
			_start(track, _places.get(track, 0.0) if track == "map" else 0.0))


func _start(track: String, from: float) -> void:
	if ResourceLoader.exists(MUSIC + track + ".ogg"):
		_music.stream = load(MUSIC + track + ".ogg")
		_music.stream.loop = true
		_music.play(from)


func toggle() -> void:
	Progress.set_sound(not Progress.sound_on)
	AudioServer.set_bus_mute(0, not Progress.sound_on)

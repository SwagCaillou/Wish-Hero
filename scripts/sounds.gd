extends Node
## Plays sounds. Names ending in _1, _2 are different takes: asking for "hit"
## picks one, never the same one twice in a row.

## The first folder holds sounds from packs that can't be shared.
const FOLDERS := ["res://assets/private/sounds/", "res://assets/sounds/"]
const VOICES := 12

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
const MUSIC := "res://assets/music/"
const MUSIC_VOLUME := -9.0
## Tracks that should stand out from the rest, and by how much.
const LOUDER := {"boss": 2.0, "opening": 7.0}
## Tracks with an echo around them, as if in a great empty hall.
const ECHOES := ["opening"]

var _music := AudioStreamPlayer.new()
var _track := ""
## Where each track was left, so the map's music picks up again after a battle.
var _places := {}
var _found := {}
var _last := {}


func _ready() -> void:
	# The music goes on while the game is paused, and the menu makes sounds.
	process_mode = PROCESS_MODE_ALWAYS
	for bus in ["Music", "Sounds"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_music.bus = "Music"
	add_child(_music)
	_music.finished.connect(func() -> void: _start(_track, 0.0))
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = "Sounds"
		add_child(voice)
		_voices.append(voice)
	set_volumes()
	var echo := AudioEffectReverb.new()
	echo.room_size = 0.85
	echo.damping = 0.6
	echo.spread = 1.0
	echo.hipass = 0.15
	echo.dry = 0.85
	echo.wet = 0.3
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), echo)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Music"), 0, false)
	# Big blows play many sounds at once. This keeps them from distorting.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())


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
		_music.volume_db = MUSIC_VOLUME + LOUDER.get(track, 0.0)
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Music"), 0, track in ECHOES)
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


## Puts the player's own volumes to work.
func set_volumes() -> void:
	for bus: Array in [["Music", Progress.music_volume], ["Sounds", Progress.sound_volume]]:
		var at := AudioServer.get_bus_index(bus[0])
		AudioServer.set_bus_mute(at, bus[1] <= 0.0)
		AudioServer.set_bus_volume_db(at, linear_to_db(maxf(bus[1], 0.001)))

extends Node



const BrowserBgmPlayer = preload("res://scripts/manus/browser_bgm_player.gd")

const SFX: = {
	"click": [preload("res://assets/template/catalog/sfxmint-ui-click/ui-click-01.wav"), preload("res://assets/template/catalog/sfxmint-ui-click/ui-click-02.wav")],
	"confirm": [preload("res://assets/template/catalog/sfxmint-ui-click/ui-click-03.wav")],
	"cancel": [preload("res://assets/template/runtime/audio/sfx/ui_cancel.ogg")],
	"error": [preload("res://assets/template/runtime/audio/sfx/ui_error.ogg")],
	"build": [preload("res://assets/template/runtime/audio/sfx/order_work.ogg")],
	"done": [preload("res://assets/template/runtime/audio/sfx/objective_secured.ogg")],
	"coin": [preload("res://assets/template/game/audio/sfx/coin.ogg")],
	"train": [preload("res://assets/template/game/audio/sfx/train.ogg")],
	"deploy": [preload("res://assets/template/runtime/audio/sfx/order_move.ogg")],
	"melee": [preload("res://assets/template/runtime/audio/sfx/impact_damage.ogg")],
	"arrow": [preload("res://assets/template/runtime/audio/sfx/attack_ranged.ogg")],
	"cannon": [preload("res://assets/template/game/audio/sfx/slam.ogg")],
	"magic": [preload("res://assets/template/runtime/audio/sfx/attack_magic.ogg")],
	"heal": [preload("res://assets/template/game/audio/sfx/ice.ogg")],
	"collapse": [preload("res://assets/template/runtime/audio/sfx/structure_destroyed.ogg")],
	"death": [preload("res://assets/template/runtime/audio/sfx/unit_death.ogg")],
	"victory": [preload("res://assets/template/game/audio/sfx/victory.ogg")],
	"defeat": [preload("res://assets/template/game/audio/sfx/defeat.ogg")],
	"levelup": [preload("res://assets/template/game/audio/sfx/levelup.ogg")],
	"alarm": [preload("res://assets/template/game/audio/sfx/ai_alarm.ogg")],
	"horn": [preload("res://assets/template/game/audio/sfx/wave_horn.ogg")],
	"power": [preload("res://assets/template/game/audio/sfx/fireball.ogg")],
	"star": [preload("res://assets/template/game/audio/sfx/capture.ogg")],
}

const MUSIC: = {
	"title": preload("res://assets/template/game/audio/music/bgm_title.ogg"),
	"battle": preload("res://assets/template/game/audio/music/bgm_battle.ogg"),
	"boss": preload("res://assets/template/game/audio/music/bgm_boss.ogg"),
}

const VOICES: = 10
const MIN_INTERVAL: = {
	"melee": 0.07, "arrow": 0.08, "cannon": 0.1, "coin": 0.05, "death": 0.12, "heal": 0.25, "magic": 0.2,
}

var _players: Array[AudioStreamPlayer] = []
var _next: = 0
var _last_played: Dictionary = { }
var _music: Node
var _current_track: = ""
var muted: = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(VOICES):
		var p: = AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_players.append(p)
	_music = BrowserBgmPlayer.new()
	_music.bus = &"Music"
	_music.volume_db = -6.0
	add_child(_music)
	var saved: = _load_settings()
	muted = bool(saved.get("muted", false))
	_apply_mute()


func play(name: String, pitch_var: float = 0.06, volume_db: float = 0.0) -> void:
	if muted:
		return
	var bank: Array = SFX.get(name, [])
	if bank.is_empty():
		return
	var now_ms: = Time.get_ticks_msec()
	var gap: = int(float(MIN_INTERVAL.get(name, 0.03)) * 1000.0)
	if now_ms - int(_last_played.get(name, -100000)) < gap:
		return
	_last_played[name] = now_ms
	var p: = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = bank[randi() % bank.size()]
	p.bus = &"UI" if name == "click" or name == "cancel" or name == "error" or name == "confirm" else &"SFX"
	p.pitch_scale = 1.0 + randf_range(- pitch_var, pitch_var)
	p.volume_db = volume_db
	p.play()


func _exit_tree() -> void:
	if _music != null and is_instance_valid(_music):
		_music.stop()
		_music.stream = null
	for p: AudioStreamPlayer in _players:
		p.stop()
		p.stream = null


func play_music(track: String) -> void:
	if _current_track == track and _music.is_playing():
		return
	var stream: AudioStream = MUSIC.get(track, null)
	if stream == null:
		return
	_current_track = track
	_music.stop()
	_music.stream = stream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_music.play()


func current_music() -> String:
	return _current_track


func toggle_mute() -> bool:
	muted = not muted
	_apply_mute()
	_save_settings()
	return muted


func _apply_mute() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted)


func _load_settings() -> Dictionary:
	if FileAccess.file_exists("user://audio.cfg"):
		var f: = FileAccess.open("user://audio.cfg", FileAccess.READ)
		if f:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				return v
	return { }


func _save_settings() -> void:
	var f: = FileAccess.open("user://audio.cfg", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({ "muted": muted }))

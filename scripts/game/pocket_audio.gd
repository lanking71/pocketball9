class_name PocketAudio
extends Node
## 포켓볼 소리: 효과음 8가지(assets/sounds/*.mp3)와 바다 친구 멘트를 내요.
## - 효과음은 바로 짧게 나요 (겹쳐도 돼요).
## - 멘트는 줄을 서요: 한 멘트가 끝나야 다음 멘트가 나와요 (두 멘트가 겹치지 않아요).
## - 효과음이 먼저 나고, 멘트는 SFX_LEAD 초 뒤에 시작해요.
## 게임(PocketballGame)의 sfx_requested / voice_requested 신호에 이어서 써요 (main.gd).

const SFX_NAMES := ["break", "pocket", "foul", "miss", "group", "win", "runout", "champion"]
## 처음 메뉴·게임 시작 소리 (7-3): 버튼 select/cancel, 친구 고르기 bubble, 랙 공 놓기 rack, 홀 바뀜 hole_next, 환영 welcome, 게임 시작 start
const MENU_NAMES := ["select", "cancel", "bubble", "rack", "hole_next", "welcome", "start"]
const ROLL_EXTRA_DB := -6.0     ## 굴러가는 소리는 배경이라 조금 작게
const ROLL_MAX_SECONDS := 12.0  ## 결과가 안 와도 이 시간이 지나면 꺼요
const DUCK_DB := -6.0           ## 캐릭터가 말하는 동안 효과음을 이만큼 줄여요
const BGM_MENU_DB := -12.0      ## 처음 메뉴 배경 음악 크기
const BGM_GAME_DB := -26.0      ## 게임 중에는 훨씬 작게
const BGM_KEY := "bgm"
## 원래 작게 녹음된 소리를 조금 더 키워요
const EXTRA_DB := {"select": 4.0}
## 이 멘트들은 바다 친구가 아니라 진행자("all") 목소리로 말해요
const HOST_WHENS := ["welcome"]
const SFX_DIR := "res://assets/sounds/"
const CHANNELS := 6
## 효과음이 난 뒤 멘트가 시작하기까지 기다리는 시간 (초)
const SFX_LEAD := 0.35
## 줄이 이만큼보다 길어지면 오래된 멘트부터 버려요 (밀리지 않게)
const MAX_QUEUE := 4
## 소리 로그 설정 (SettingsStore [pocketball] sound_log). 켜면 소리 날 때마다 출력 창에 한 줄 찍어요.
const LOG_KEY := "sound_log"

## 소리를 낼지 (SoundBoard 와 같이 S 키로 끄고 켜요)
var enabled := true
## 멘트 도구 (F2 의 AI 음성 켜기와 같은 것)
var voice_bank: VoiceBank
## 게임 (캐릭터 id 를 알려 줘요)
var game
## 줄 서 있는 멘트: [{when, char}]
var queue: Array[Dictionary] = []
## 마지막으로 낸 효과음 / 멘트 이름 (시험용 기록)
var played_sfx: Array[String] = []
var spoken: Array[String] = []
## 시험에서 바꿔 끼우는 자리: 멘트 말하기 (when, char) -> 했는지, 말하는 중인지
var speaker: Callable = func(when: String, char_id: String) -> bool: return voice_bank != null and voice_bank.say(when, char_id)
var is_speaking: Callable = func() -> bool: return voice_bank != null and voice_bank.is_busy()

## 배경 음악을 켤지 (F2 에서 켜고 꺼요, 저장돼요)
var bgm_enabled := true
## 지금 배경 음악 단계: "" (꺼짐), "menu", "game"
var bgm_mode := ""
## 캐릭터가 말하는 동안 효과음을 줄이는 중인지
var ducked := false

var _bases := {}  ## 플레이어마다 원래 크기
var _roll_player := AudioStreamPlayer.new()
var _roll_timer := Timer.new()
var _bgm_player := AudioStreamPlayer.new()
var _bgm_tween: Tween
var _rng := RandomNumberGenerator.new()
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _gains: Dictionary = {}
var _wait := 0.0
## 소리 로그 켜기 (F2 에서 끌 수 있어요)
var log_enabled := true
## 찍은 로그 줄들 (시험용)
var log_lines: Array[String] = []


func _ready() -> void:
	log_enabled = bool(SettingsStore.get_value("pocketball", LOG_KEY, true))
	bgm_enabled = bool(SettingsStore.get_value("pocketball", BGM_KEY, true))
	_rng.randomize()
	_gains = AudioBalance.load_data()
	for sfx_name in SFX_NAMES + MENU_NAMES:
		var path: String = SFX_DIR + sfx_name + ".mp3"
		if ResourceLoader.exists(path):
			_streams[sfx_name] = load(path)
	for i in CHANNELS:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_load_loop(_roll_player, "roll", false)
	_load_loop(_bgm_player, "bgm", true)
	add_child(_roll_player)
	add_child(_bgm_player)
	_roll_timer.one_shot = true
	_roll_timer.timeout.connect(stop_roll)
	add_child(_roll_timer)
	_add_limiter()
	# 시작할 때 한 번: 소리 파일을 다 불러왔는지 (안 불러왔으면 import 문제예요)
	var voice_count := 0
	if voice_bank != null:
		voice_count = voice_bank.reload()
	_log("[SOUND] 효과음 %d/%d 불러옴 · 굴러가는 소리 %s · 배경 음악 %s · 멘트 묶음 %d · 소리 %s" % [
		_streams.size(), SFX_NAMES.size() + MENU_NAMES.size(), "있음" if _roll_player.stream != null else "없음",
		"있음" if _bgm_player.stream != null else "없음", voice_count, "켬" if enabled else "끔"])
	if _streams.size() < SFX_NAMES.size() + MENU_NAMES.size():
		push_warning("[SOUND] 효과음 파일을 못 불러왔어요. Godot 에서 프로젝트를 다시 열어 import 가 끝나게 해 주세요.")


func set_log_enabled(value: bool) -> void:
	log_enabled = value
	SettingsStore.set_values("pocketball", {LOG_KEY: value})


func _log(text: String) -> void:
	log_lines.append(text)
	if log_enabled:
		print(text)


## 게임의 sfx_requested 에 이어요. 버튼 소리(ButtonSounds)도 이걸 써요.
func play_sfx(sfx_name: String, pitch := 1.0) -> void:
	played_sfx.append(sfx_name)
	if sfx_name != "select" and sfx_name != "cancel" and sfx_name != "bubble":
		_wait = SFX_LEAD
	if not enabled:
		_log("[SFX] %s (소리 꺼짐 S)" % sfx_name)
		return
	if not _streams.has(sfx_name):
		_log("[SFX] %s (파일 없음!)" % sfx_name)
		return
	_log("[SFX] %s" % sfx_name)
	if sfx_name == "rack":
		pitch *= _rng.randf_range(0.94, 1.1)  # 딱딱딱이 똑같지 않게
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _streams[sfx_name]
	_bases[player] = AudioBalance.sfx_gain_db(_gains, sfx_name) + float(EXTRA_DB.get(sfx_name, 0.0))
	player.volume_db = _bases[player] + (DUCK_DB if ducked else 0.0)
	player.pitch_scale = pitch
	player.play()


## ButtonSounds 가 부르는 이름 (SoundBoard.play 와 똑같은 모양)
func play(sound_name: String, pitch := 1.0) -> void:
	play_sfx(sound_name, pitch)


## 캐릭터가 말하는 동안 효과음·배경 음악을 줄이고, 끝나면 되돌려요 (볼링 duck 그대로)
func set_ducked(on: bool) -> void:
	if on == ducked:
		return
	ducked = on
	for player in _bases:
		player.volume_db = _bases[player] + (DUCK_DB if on else 0.0)
	_roll_player.volume_db += DUCK_DB if on else -DUCK_DB
	_bgm_player.volume_db += DUCK_DB if on else -DUCK_DB


func start_roll() -> void:
	if not enabled or _roll_player.stream == null:
		return
	_roll_player.volume_db = AudioBalance.sfx_gain_db(_gains, "roll") + ROLL_EXTRA_DB + (DUCK_DB if ducked else 0.0)
	if not _roll_player.playing:
		_log("[SFX] roll 시작")
	_roll_player.play()
	_roll_timer.start(ROLL_MAX_SECONDS)


func stop_roll() -> void:
	if _roll_player.playing:
		_log("[SFX] roll 멈춤")
	_roll_player.stop()
	_roll_timer.stop()


func rolling_sound() -> bool:
	return _roll_player.playing


## 배경 음악: "menu" (처음 메뉴, 보통) / "game" (게임 중, 아주 작게) / "" (끔). 소리가 꺼져 있거나 F2 에서 껐으면 안 나요.
func set_bgm(mode: String) -> void:
	bgm_mode = mode
	if _bgm_tween:
		_bgm_tween.kill()
	if mode == "" or not bgm_enabled or not enabled or _bgm_player.stream == null:
		if _bgm_player.playing:
			_log("[BGM] 끔")
		_bgm_player.stop()
		return
	var target := AudioBalance.sfx_gain_db(_gains, "bgm") + (BGM_MENU_DB if mode == "menu" else BGM_GAME_DB) + (DUCK_DB if ducked else 0.0)
	if not _bgm_player.playing:
		_bgm_player.volume_db = target - 12.0
		_bgm_player.play()
		_log("[BGM] 시작 (%s)" % ("처음 메뉴" if mode == "menu" else "게임 중, 작게"))
	else:
		_log("[BGM] %s" % ("크게 (처음 메뉴)" if mode == "menu" else "작게 (게임 중)"))
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(_bgm_player, "volume_db", target, 0.8)


func set_bgm_enabled(value: bool) -> void:
	bgm_enabled = value
	SettingsStore.set_values("pocketball", {BGM_KEY: value})
	set_bgm(bgm_mode if value else "")
	if value and bgm_mode == "":
		bgm_mode = "menu"


func is_bgm_playing() -> bool:
	return _bgm_player.playing


## 소리 켜기/끄기 (S 키). 끄면 배경 음악·굴러가는 소리도 멈춰요.
func set_enabled(value: bool) -> void:
	enabled = value
	if not value:
		stop_roll()
		_bgm_player.stop()
	else:
		set_bgm(bgm_mode)


func _load_loop(player: AudioStreamPlayer, sfx_name: String, _music: bool) -> void:
	var path: String = SFX_DIR + sfx_name + ".mp3"
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path).duplicate()
	if stream is AudioStreamMP3:
		stream.loop = true  # 끊김 없이 반복
	player.stream = stream


## 여러 소리가 겹쳐도 찢어지지 않게 전체 소리 꼭대기를 -1 dB 에서 눌러 줘요 (볼링 그대로)
func _add_limiter() -> void:
	var bus := AudioServer.get_bus_index("Master")
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectHardLimiter:
			return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(bus, limiter)


## 게임의 voice_requested 에 이어요: p 번째 사람(캐릭터)이 when 을 말해요 (줄 서요)
func say(when: String, player: int) -> void:
	var char_id := ""
	if game != null and player >= 0 and player < game.friends.size():
		char_id = game.friends[player]
	if when == "first":  # "게임 시작! 첫 브레이크는 ○○!" 는 진행자 목소리, 이름별 파일
		when = "first_" + char_id
		char_id = VoiceBank.ALL
	elif when.begins_with("hole_") or HOST_WHENS.has(when):
		char_id = VoiceBank.ALL
	queue.append({"when": when, "char": char_id})
	while queue.size() > MAX_QUEUE:
		queue.pop_front()


## 줄을 모두 지워요 (처음 메뉴로 돌아갈 때)
func clear() -> void:
	queue.clear()
	if voice_bank != null:
		voice_bank.stop()


## 친구 id 로 바로 말하게 (친구 고를 때 인사: delay 만큼 퐁 소리 뒤에)
func say_char(when: String, char_id: String) -> void:
	queue.append({"when": when, "char": char_id})
	while queue.size() > MAX_QUEUE:
		queue.pop_front()


func _process(delta: float) -> void:
	var talking: bool = is_speaking.call()
	if talking != ducked:
		set_ducked(talking)
	if _wait > 0.0:
		_wait -= delta
		return
	if queue.is_empty() or not enabled or is_speaking.call():
		return
	var next: Dictionary = queue.pop_front()
	if speaker.call(next["when"], next["char"]):
		spoken.append(next["when"])
		var file := voice_bank.last_file if voice_bank != null else ""
		_log("[VOICE] %s (%s)" % [file.get_basename() if file != "" else next["when"], next["char"]])
	else:
		var why := "멘트 없음"
		if voice_bank != null and not voice_bank.enabled:
			why = "F2 AI 음성이 꺼져 있어요"
		_log("[VOICE] %s (%s) 못 했어요: %s" % [next["when"], next["char"], why])

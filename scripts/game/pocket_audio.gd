class_name PocketAudio
extends Node
## 포켓볼 소리: 효과음 8가지(assets/sounds/*.mp3)와 바다 친구 멘트를 내요.
## - 효과음은 바로 짧게 나요 (겹쳐도 돼요).
## - 멘트는 줄을 서요: 한 멘트가 끝나야 다음 멘트가 나와요 (두 멘트가 겹치지 않아요).
## - 효과음이 먼저 나고, 멘트는 SFX_LEAD 초 뒤에 시작해요.
## 게임(PocketballGame)의 sfx_requested / voice_requested 신호에 이어서 써요 (main.gd).

const SFX_NAMES := ["break", "pocket", "foul", "miss", "group", "win", "runout", "champion"]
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
	_gains = AudioBalance.load_data()
	for sfx_name in SFX_NAMES:
		var path: String = SFX_DIR + sfx_name + ".mp3"
		if ResourceLoader.exists(path):
			_streams[sfx_name] = load(path)
	for i in CHANNELS:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	# 시작할 때 한 번: 소리 파일을 다 불러왔는지 (안 불러왔으면 import 문제예요)
	var voice_count := 0
	if voice_bank != null:
		voice_count = voice_bank.reload()
	_log("[SOUND] 효과음 %d/%d 불러옴 · 멘트 묶음 %d · 소리 %s" % [_streams.size(), SFX_NAMES.size(), voice_count, "켬" if enabled else "끔"])
	if _streams.size() < SFX_NAMES.size():
		push_warning("[SOUND] 효과음 파일을 못 불러왔어요. Godot 에서 프로젝트를 다시 열어 import 가 끝나게 해 주세요.")


func set_log_enabled(value: bool) -> void:
	log_enabled = value
	SettingsStore.set_values("pocketball", {LOG_KEY: value})


func _log(text: String) -> void:
	log_lines.append(text)
	if log_enabled:
		print(text)


## 게임의 sfx_requested 에 이어요
func play_sfx(sfx_name: String) -> void:
	played_sfx.append(sfx_name)
	_wait = SFX_LEAD
	if not enabled:
		_log("[SFX] %s (소리 꺼짐 S)" % sfx_name)
		return
	if not _streams.has(sfx_name):
		_log("[SFX] %s (파일 없음!)" % sfx_name)
		return
	_log("[SFX] %s" % sfx_name)
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _streams[sfx_name]
	player.volume_db = AudioBalance.sfx_gain_db(_gains, sfx_name)
	player.play()


## 게임의 voice_requested 에 이어요: p 번째 사람(캐릭터)이 when 을 말해요 (줄 서요)
func say(when: String, player: int) -> void:
	var char_id := ""
	if game != null and player >= 0 and player < game.friends.size():
		char_id = game.friends[player]
	queue.append({"when": when, "char": char_id})
	while queue.size() > MAX_QUEUE:
		queue.pop_front()


## 줄을 모두 지워요 (처음 메뉴로 돌아갈 때)
func clear() -> void:
	queue.clear()
	if voice_bank != null:
		voice_bank.stop()


func _process(delta: float) -> void:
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

class_name SoundBoard
extends Node
## 효과음 담당이에요. play("flip") 처럼 이름만 말하면 그 소리를 내요.
## 소리 파일은 assets/sounds/ 에 있어요.
##   - 새 소리: tools/make_sfx.py 로 ElevenLabs 에서 만들어 --pick 으로 고른 이름.mp3 (먼저 써요)
##   - 예전 소리: tools/make_sounds.py 로 직접 만든 이름.wav (새 소리가 없을 때 대신해요. 지우지 않아요)
##
## ★ 절대 무음 금지: 어떤 이름이든 "진짜 파일 → STAND_INS(비슷한 소리로 대신) → 기본 flip / win" 순서로 찾아서
##   반드시 소리가 나게 해요. 정말 아무 파일도 없을 때만 조용해요.
## ★ 소리 기록: 소리를 낼 때마다 settings/logs/sound_YYYYMMDD.txt 에 한 줄 남겨요.
##   "시각  이름 → 실제파일 dB 결과"  (결과 = ok / 대신함 / 파일없음 / 꺼짐)
##   게임을 시작할 때는 소리 장치, Master 볼륨, 빠진 소리 파일도 적어요. (소리가 안 날 때 이 파일을 봐요)
## ★ 소리 크기는 sfx_gain.json (python tools/make_sfx.py --balance) 값으로 음성 멘트와 맞추고,
##   EXTRA_DB 로 "약한 일 < 센 일" 차이를 주고, 전체 소리 꼭대기는 -1 dB 에서 눌러요(리미터).
## ★ 캐릭터가 말할 때는 효과음을 DUCK_DB 만큼 줄여요 (set_ducked).
## 게임 전용 소리는 register() 로 더해요.

const SOUND_DIR := "res://assets/sounds/"
## 공통 소리 이름 (뜻은 tools/sfx_list.csv):
##   flip 톡 · turn 차례 · miss 실패 · win 성공 · select 고르기 · cancel 되돌리기 · start 시작 · count 점수 세기
##   hit_small/hit_good/hit_great/legend 사건 등급 · cheer 환호 · hole_win 홀 우승 · champion 최종 우승
const NAMES := ["flip", "turn", "miss", "win", "select", "cancel", "start", "count",
	"hit_small", "hit_good", "hit_great", "legend", "cheer", "hole_win", "champion"]
## 소리 파일 종류. 앞에 있는 것부터 찾아요. (새 소리 mp3 → ogg → 예전 소리 wav)
const EXTENSIONS := ["mp3", "ogg", "wav"]
## 이름의 파일이 없을 때 대신 낼 소리: 이름 → [대신할 소리, 피치 배율]
const STAND_INS := {
	"select": ["flip", 1.25], "cancel": ["flip", 0.8], "start": ["turn", 1.0],
	"count": ["flip", 1.5], "hit_small": ["flip", 1.0], "hit_good": ["flip", 1.3],
	"hit_great": ["win", 1.1], "legend": ["win", 0.9], "cheer": ["win", 1.4],
	"hole_win": ["win", 1.0], "champion": ["win", 0.9],
}
## 진짜 파일도, 위의 대신할 소리도 없을 때 마지막으로 찾는 소리 (앞에 있는 것부터)
const DEFAULT_SOUNDS := ["flip", "win"]
## 크기를 맞춘 뒤에 일부러 주는 차이 (dB): 약한 사건 < 센 사건
const EXTRA_DB := {"hit_small": -5.0, "hit_good": -2.5, "count": -4.0, "cheer": -4.0}
## 캐릭터가 말하는 동안 효과음을 이만큼 줄여요
const DUCK_DB := -6.0
## 전체 소리 꼭대기 (리미터)
const LIMITER_DB := -1.0
## 소리를 동시에 몇 개까지 낼 수 있는지
const CHANNELS := 8

## 소리를 낼 때마다 알려줘요 (부른 이름 그대로). 테스트에서 어떤 소리가 났는지 확인할 때 써요.
signal played(sound_name: String)

## 소리를 켤지 (S 키로 끄고 켤 수 있어요)
@export var enabled: bool = true
## 전체 소리 크기 (0 = 보통, -10 = 작게)
@export var volume_db: float = 0.0
## 소리 기록 파일을 쓸지 (시험할 때는 끄고, 켤 때는 log_folder 를 정해요)
var log_enabled := true
var log_folder := ""  ## 비어 있으면 설정 폴더 안의 logs
## 캐릭터가 말하는 중이라 효과음을 줄였는지
var ducked := false
## 게임이 더한 소리 이름들
var extra_names: Array[String] = []
var stand_ins: Dictionary = STAND_INS.duplicate()
var extra_db: Dictionary = EXTRA_DB.duplicate()
## 지금 쓰는 기록 파일의 전체 경로
var log_path := ""

var _streams: Dictionary = {}
var _paths: Dictionary = {}  ## 소리 이름 → 불러온 파일 경로
var _players: Array[AudioStreamPlayer] = []
var _bases: Array[float] = []  ## 소리마다 원래 크기 (말하는 동안 줄였다가 되돌릴 때 써요)
var _next := 0
## 소리마다 더할 크기 (dB). 음성 멘트와 어울리게 sfx_gain.json 에서 읽어요.
var _gains: Dictionary = {}
var _log_file: FileAccess
var _log_date := ""
var _ready_done := false


func _ready() -> void:
	_gains = AudioBalance.load_data()
	_load_streams(all_names())
	for i in range(CHANNELS):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
		_bases.append(0.0)
	_add_limiter()
	_ready_done = true
	_log_startup()


## 게임 전용 소리를 더해요. new_stand_ins = 파일이 없을 때 대신할 소리, new_extra_db = 일부러 주는 크기 차이.
## 예) sounds.register(["ball_hit"], {"ball_hit": ["flip", 1.1]})
func register(names: Array, new_stand_ins := {}, new_extra_db := {}) -> void:
	var added: Array[String] = []
	for n in names:
		if not (n in NAMES) and not (n in extra_names):
			extra_names.append(str(n))
			added.append(str(n))
	stand_ins.merge(new_stand_ins, true)
	extra_db.merge(new_extra_db, true)
	if _ready_done:
		_load_streams(added)


func all_names() -> Array[String]:
	var all: Array[String] = []
	for n in NAMES:
		all.append(n)
	all.append_array(extra_names)
	return all


func _load_streams(names: Array) -> void:
	for sound_name in names:
		var path := find_path(sound_name, func(p: String) -> bool: return ResourceLoader.exists(p))
		if path == "":
			continue
		var stream = load(path)
		if stream != null:
			_streams[sound_name] = stream  # 가장 앞에 있는 종류(새 소리)를 써요
			_paths[sound_name] = path


## 이름에 맞는 소리를 내요. 이미 다른 소리가 나는 중이어도 겹쳐서 나요.
func play(sound_name: String, pitch: float = 1.0) -> void:
	if not enabled:
		_log(sound_name, "", 0.0, "꺼짐")
		return
	var found := resolve(sound_name, func(n: String) -> bool: return _streams.has(n), stand_ins)
	var real_name: String = found[0]
	if real_name == "" or _players.is_empty():
		_log(sound_name, "", 0.0, "파일없음")
		return
	var index := _next
	_next = (_next + 1) % _players.size()
	var player := _players[index]
	_bases[index] = volume_db + AudioBalance.sfx_gain_db(_gains, real_name) + float(extra_db.get(sound_name, 0.0))  # 음성 멘트와 크기 맞추기
	player.stream = _streams[real_name]
	player.volume_db = _bases[index] + (DUCK_DB if ducked else 0.0)
	player.pitch_scale = pitch * float(found[1])
	player.play()
	_log(sound_name, str(_paths.get(real_name, real_name)).get_file(), player.volume_db, "ok" if real_name == sound_name else "대신함")
	played.emit(sound_name)


## 캐릭터가 말하는 동안 효과음을 줄여요 (끝나면 되돌려요)
func set_ducked(on: bool) -> void:
	if on == ducked:
		return
	ducked = on
	for i in _players.size():
		_players[i].volume_db = _bases[i] + (DUCK_DB if on else 0.0)


## 소리 켜기/끄기. 바뀐 뒤 상태(true = 켜짐)를 돌려줘요.
func toggle() -> bool:
	enabled = not enabled
	if not enabled:
		for player in _players:
			player.stop()
	return enabled


func has_sound(sound_name: String) -> bool:
	return resolve(sound_name, func(n: String) -> bool: return _streams.has(n), stand_ins)[0] != ""


## 진짜 파일이 없는 소리 이름들 (대신할 소리로 나는 것 + 아예 못 내는 것)
func missing_names() -> Array[String]:
	var missing: Array[String] = []
	for n in all_names():
		if not _streams.has(n):
			missing.append(n)
	return missing


## 어떤 소리를 낼지 정해요. 돌려주는 값: [실제 소리 이름, 피치 배율] (아무것도 없으면 ["", 1.0])
## 순서: ① 그 이름의 파일 → ② 대신할 소리(stand_ins, 다시 대신하는 것까지) → ③ 기본 소리(flip → win)
## has_stream = 이름을 주면 그 소리가 있는지 알려 주는 함수 (시험할 때 가짜를 넣을 수 있어요)
static func resolve(sound_name: String, has_stream: Callable, stands: Dictionary = STAND_INS) -> Array:
	if has_stream.call(sound_name):
		return [sound_name, 1.0]
	var current := sound_name
	var pitch := 1.0
	for hop in 3:
		if not stands.has(current):
			break
		var stand: Array = stands[current]
		current = str(stand[0])
		pitch *= float(stand[1])
		if has_stream.call(current):
			return [current, pitch]
	for fallback in DEFAULT_SOUNDS:
		if has_stream.call(fallback):
			return [fallback, 1.0]
	return ["", 1.0]


## 이름에 해당하는 소리 파일 경로를 찾아요 (새 소리 mp3 → ogg → 예전 wav 순서). 없으면 "".
static func find_path(sound_name: String, exists: Callable) -> String:
	for ext in EXTENSIONS:
		var path: String = SOUND_DIR + sound_name + "." + ext
		if exists.call(path):
			return path
	return ""


## 소리 기록 한 줄: "시각  이름 → 파일 dB 결과"
static func log_line(time_text: String, sound_name: String, file: String, db: float, result: String) -> String:
	return "%s\t%s → %s %.1fdB %s" % [time_text, sound_name, file if file != "" else "-", db, result]


## 여러 소리가 겹쳐도 찢어지지 않게, 전체 소리의 꼭대기를 -1 dB 에서 눌러 줘요 (리미터)
func _add_limiter() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectHardLimiter:
			return  # 화면을 다시 불러도 한 번만
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = LIMITER_DB
	AudioServer.add_bus_effect(bus, limiter)


# ---------- 소리 기록 ----------

## 게임을 시작할 때: 소리 장치, Master 볼륨/음소거, 빠진 소리 파일을 적어요
func _log_startup() -> void:
	if not log_enabled:
		return
	_write("# 시작 %s · 게임 버전 %s" % [Time.get_datetime_string_from_system(false, true), GameVersion.text()])
	_write("# 소리 장치: %s (목록: %s)" % [AudioServer.output_device, ", ".join(AudioServer.get_output_device_list())])
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		_write("# Master 볼륨 %.1f dB, 음소거 %s" % [AudioServer.get_bus_volume_db(bus), "예" if AudioServer.is_bus_mute(bus) else "아니요"])
	var stand_in: Array[String] = []
	var silent: Array[String] = []
	for n in missing_names():
		if resolve(n, func(x: String) -> bool: return _streams.has(x), stand_ins)[0] == "":
			silent.append(n)
		else:
			stand_in.append(n)
	_write("# 소리 켜짐: %s · 파일 있는 소리 %d개" % ["예" if enabled else "아니요", _streams.size()])
	_write("# 빠진 소리 파일 (비슷한 소리로 대신 나요): %s" % (", ".join(stand_in) if not stand_in.is_empty() else "없음"))
	_write("# 아예 소리를 못 내는 이름: %s" % (", ".join(silent) if not silent.is_empty() else "없음"))


func _log(sound_name: String, file: String, db: float, result: String) -> void:
	if log_enabled:
		_write(log_line(Time.get_time_string_from_system(), sound_name, file, db, result))


func _write(line: String) -> void:
	var today := Time.get_date_string_from_system()
	if _log_file == null or today != _log_date:
		_open_log(today)
	if _log_file != null:
		_log_file.store_line(line)
		_log_file.flush()  # 갑자기 꺼져도 남게 바로 저장해요


func _open_log(date: String) -> void:
	_log_date = date
	var dir := log_folder if log_folder != "" else SettingsStore.location().path_join("logs")
	var path := dir.path_join("sound_%s.txt" % date.replace("-", ""))
	if path.begins_with("user://"):
		path = ProjectSettings.globalize_path(path)
	log_path = path
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	_log_file = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if _log_file != null:
		_log_file.seek_end()

class_name PocketSettings
extends RefCounted
## 게임 설정 4개: 난이도, 초보 모드, 한 차례 최대 연속, 프리볼 방식.
## SettingsStore 의 [pocketball] 에 저장해요. F2 설정 화면과 터치 메뉴가 같은 값을 바꿔요.

const SECTION := "pocketball"
## 난이도: 이름, 당구공 그림 지름 (mm), 반지름 (mm)
const DIFFICULTIES := [
	{"name": "아마추어", "diameter": 240, "radius": PoolTable.RADIUS_AMATEUR},
	{"name": "프로", "diameter": 170, "radius": PoolTable.RADIUS_PRO},
	{"name": "투어프로", "diameter": 120, "radius": PoolTable.RADIUS_TOUR}]
## 한 차례 최대 연속 (0 = 제한 없음)
const STREAKS := [0, 3, 5, 7]
const FREE_MODES := ["첫 실수 봐주기", "공 아무 데나 놓기"]
const KEYS := ["difficulty", "beginner", "streak", "free_mode"]

## 난이도 번호 (0 아마추어, 1 프로, 2 투어프로)
var difficulty := 0
var beginner := false
## STREAKS 의 번호
var streak_index := 0
## FREE_MODES 의 번호
var free_mode := 0


## 저장된 값을 읽어요 (이상한 값은 기본값으로)
func load_saved() -> void:
	difficulty = clampi(int(SettingsStore.get_value(SECTION, "difficulty", 0)), 0, DIFFICULTIES.size() - 1)
	beginner = bool(SettingsStore.get_value(SECTION, "beginner", false))
	streak_index = clampi(int(SettingsStore.get_value(SECTION, "streak_index", 0)), 0, STREAKS.size() - 1)
	free_mode = clampi(int(SettingsStore.get_value(SECTION, "free_mode", 0)), 0, FREE_MODES.size() - 1)


func save() -> void:
	SettingsStore.set_values(SECTION, {"difficulty": difficulty, "beginner": beginner,
		"streak_index": streak_index, "free_mode": free_mode})


func radius() -> float:
	return DIFFICULTIES[difficulty]["radius"]


func max_streak() -> int:
	return STREAKS[streak_index]


func free_anywhere() -> bool:
	return free_mode == 1


## 이름(key)으로 값을 바꿔요. 값이 범위 밖이면 무시. 바꿨으면 true.
func set_value(key: String, value: int) -> bool:
	match key:
		"difficulty":
			if value < 0 or value >= DIFFICULTIES.size():
				return false
			difficulty = value
		"beginner":
			beginner = value != 0
		"streak":
			if value < 0 or value >= STREAKS.size():
				return false
			streak_index = value
		"free_mode":
			if value < 0 or value >= FREE_MODES.size():
				return false
			free_mode = value
		_:
			return false
	save()
	return true


## 터치 버튼: 다음 값으로 돌려요
func cycle(key: String) -> void:
	match key:
		"difficulty":
			set_value(key, (difficulty + 1) % DIFFICULTIES.size())
		"beginner":
			set_value(key, 0 if beginner else 1)
		"streak":
			set_value(key, (streak_index + 1) % STREAKS.size())
		"free_mode":
			set_value(key, (free_mode + 1) % FREE_MODES.size())


func value_of(key: String) -> int:
	match key:
		"difficulty":
			return difficulty
		"beginner":
			return 1 if beginner else 0
		"streak":
			return streak_index
		"free_mode":
			return free_mode
	return 0


func streak_text() -> String:
	return "제한 없음" if max_streak() == 0 else "%d번" % max_streak()


## 터치 버튼 글자: "난이도: 아마추어"
func button_text(key: String) -> String:
	match key:
		"difficulty":
			return "난이도: %s" % DIFFICULTIES[difficulty]["name"]
		"beginner":
			return "초보 모드: %s" % ("켬" if beginner else "끔")
		"streak":
			return "연속 제한: %s" % streak_text()
		"free_mode":
			return "프리볼: %s" % FREE_MODES[free_mode]
	return ""


## 모니터 위쪽 작은 글자: "아마추어 · 초보 모드 · 연속 제한 없음"
func summary() -> String:
	var parts: PackedStringArray = [DIFFICULTIES[difficulty]["name"]]
	parts.append("초보 모드" if beginner else "초보 모드 끔")
	parts.append("연속 제한 없음" if max_streak() == 0 else "연속 제한 %d번" % max_streak())
	if free_anywhere():
		parts.append("프리볼 아무 데나")
	return " · ".join(parts)

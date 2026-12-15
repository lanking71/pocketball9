class_name MonitorFx
extends CanvasLayer
## 모니터(2번 화면) 연출 줄 세우기. 게임(PocketballGame)이 effect(kind, data) 로 알려 주면
## 줄을 세워서 하나씩, 하네스 연출(ShowEffects)의 "사건 등급"으로 바꿔 보여 줘요. (이 파일은 등급만 정해요)
## 연출 도중에 공이 또 멈춰도 결과는 줄 서서 차례대로 나와요. 줄이 길면 조금씩 빨라져요.
##
## 등급:  FOUL·MISS·EARLY8 = miss ("앗! 파울")      GROUP·POCKET(1개)·START = good ("3번 IN!")
##        POCKET 2연속 이상·브레이크에서 넣음·LAST = great     EIGHT_BALL·RUN_OUT·BREAK_RUN = legend
##        SCORECARD = 홀 스코어카드   CHAMPION = 우승 화면
## 공이 사람 칸으로 날아가는 그림만 이 층(CanvasLayer)이 직접 그려요.

const DURATIONS := {"GROUP": 1.4, "POCKET": 0.9, "FOUL": 1.5, "MISS": 1.1, "EARLY8": 1.6,
	"EIGHT_BALL": 2.6, "START": 2.2, "RUN_OUT": 3.2, "BREAK_RUN": 3.4, "LAST": 1.9,
	"SCORECARD": 6.0, "CHAMPION": 4.5, "NEXT_HOLE": 0.05}
const GOLD := Color(1.0, 0.85, 0.3)
const RED := Color(1.0, 0.25, 0.25)

## 이름·그림을 알려 주는 게임 (PocketballGame)
var game
## 큰 글씨가 나오는 자리(차례 화면)와 화면 크기
var stage := Rect2(40, 600, 1000, 480)
var screen := Vector2(1080, 1920)
## 사람 칸 첫 줄 자리와 줄 간격 (공이 날아가 붙는 곳)
var card_origin := Vector2(100, 1320)
var card_step := 46.0
## 사람 칸마다 공이 붙을 자리 (PoolView 가 알려 줘요). 비어 있으면 card_origin + card_step 으로 계산
var card_spots: Array = []
## 공이 날아오기 시작하는 자리 (작은 당구대 가운데)
var fly_from := Vector2(540, 480)
## 줄 서 있는 연출 (맨 앞이 지금 하는 것) — 시험에서 순서를 확인해요
var queue: Array[Dictionary] = []
var current: Dictionary = {}

var _canvas := Control.new()
var _t := 0.0
## 하네스 연출 묶음 (main 이 넣어 줘요). 없으면 등급 연출은 건너뛰어요 (시험).
var effects: ShowEffects
## 마지막으로 부른 등급 (시험에서 확인해요)
var last_tier := ""


func _init() -> void:
	layer = 7  # 처음 메뉴(8)·설정(9, 10) 아래, 모니터 글씨 위
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.size = Vector2(1920, 1920)
	_canvas.draw.connect(_paint)
	add_child(_canvas)
	set_process(true)


func set_layout(new_screen: Vector2, new_stage: Rect2, cards: Vector2) -> void:
	screen = new_screen
	stage = new_stage
	card_origin = cards


## 연출 하나를 줄에 세워요
func play(kind: String, data: Dictionary = {}) -> void:
	if kind == "CLEAR":
		clear()
		return
	queue.append({"kind": kind, "data": data})


func clear() -> void:
	queue.clear()
	current = {}
	if effects != null:
		effects.clear()
	_canvas.queue_redraw()


## 줄 서 있는 연출 종류들 (지금 하는 것 포함, 순서대로)
func pending_kinds() -> Array:
	var result: Array = []
	if not current.is_empty():
		result.append(current["kind"])
	for entry in queue:
		result.append(entry["kind"])
	return result


func busy() -> bool:
	return not current.is_empty() or not queue.is_empty()


func _process(delta: float) -> void:
	if current.is_empty() and not queue.is_empty():
		_start(queue.pop_front())
	if current.is_empty():
		return
	_t += delta
	if _t >= current["dur"]:
		current = {}
		_canvas.queue_redraw()
		if not queue.is_empty():
			_start(queue.pop_front())
		return
	if current["kind"] == "POCKET":
		_canvas.queue_redraw()


func _start(entry: Dictionary) -> void:
	current = entry
	_t = 0.0
	var kind: String = entry["kind"]
	var data: Dictionary = entry["data"]
	var dur: float = DURATIONS.get(kind, 1.2)
	if queue.size() >= 3:
		dur *= 0.6  # 줄이 길면 빨리빨리
	current["dur"] = dur
	_show_tier(kind, data)


## 사건 하나를 등급 연출로 바꿔요
func _show_tier(kind: String, data: Dictionary) -> void:
	var info := describe(current)
	var tier: String = info.get("tier", "")
	last_tier = tier if tier != "" else kind.to_lower()
	if effects == null:
		return
	var text: String = info["text"]
	var sub: String = info["sub"]
	match kind:
		"NEXT_HOLE":
			effects.cards.hide_now()
			return
		"SCORECARD":
			effects.hole_win(game.scorecard_data() if game else {})
			return
		"CHAMPION":
			effects.champion(game.champion_data() if game else {})
			return
	match tier:
		"miss":
			effects.tier_miss(text, sub)
		"good":
			effects.tier_good(text, sub)
		"great":
			effects.tier_great(text, sub)
		"legend":
			effects.tier_legend(text, sub)


# ---------- 그리기 ----------

## 이 연출의 등급(tier), 큰 글씨, 작은 글씨
func describe(entry: Dictionary) -> Dictionary:
	var kind: String = entry["kind"]
	var data: Dictionary = entry["data"]
	var p: int = int(data.get("player", 0))
	var who: String = game.name_of(p) if game else "P%d" % (p + 1)
	match kind:
		"GROUP":
			var group_text := "띠공" if data.get("group", "") == "STRIPE" else "색깔공"
			return {"tier": "good", "text": "%s은 %s!" % [who, group_text] if _has_batchim(who) else "%s는 %s!" % [who, group_text], "sub": ""}
		"POCKET":
			var streak: int = int(data.get("streak", 0))
			var ball: int = int(data.get("ball", 0))
			if streak >= 2:
				return {"tier": "great", "text": "%d연속!" % streak, "sub": "%d번 IN!" % ball}
			if bool(data.get("broke", false)):
				return {"tier": "great", "text": "%d번 IN!" % ball, "sub": "브레이크에서 들어갔어요"}
			return {"tier": "good", "text": "%d번 IN!" % ball, "sub": ""}
		"FOUL":
			var next: int = int(data.get("next", -1))
			var sub := ""
			if next >= 0:
				sub = "→ %s  ★ FREE BALL" % (game.name_of(next) if game else "P%d" % (next + 1))
			return {"tier": "miss", "text": "앗! 파울", "sub": sub}
		"MISS":
			return {"tier": "miss", "text": "앗! 아쉬워요", "sub": ""}
		"START":
			return {"tier": "good", "text": "GAME START!", "sub": "첫 브레이크는 %s!" % who}
		"EARLY8":
			return {"tier": "miss", "text": "앗! 8번 일찍", "sub": "%s 탈락" % who}
		"EIGHT_BALL":
			return {"tier": "legend", "text": "8 BALL!", "sub": "%s 홀 승리" % who}
		"RUN_OUT":
			return {"tier": "legend", "text": "RUN OUT!", "sub": "%s 한 차례에 끝!" % who}
		"BREAK_RUN":
			return {"tier": "legend", "text": "BREAK & RUN!", "sub": "%s 브레이크부터 8번까지!" % who}
		"LAST":
			return {"tier": "great", "text": "홀 승리!", "sub": "%s만 남았어요" % who}
		"SCORECARD", "CHAMPION":
			return {"tier": "", "text": "", "sub": ""}
	return {"tier": "", "text": "", "sub": ""}


## 받침 있는 이름이면 "은", 없으면 "는"
static func _has_batchim(word: String) -> bool:
	if word == "":
		return false
	var code := word.unicode_at(word.length() - 1)
	if code < 0xAC00 or code > 0xD7A3:
		return false
	return (code - 0xAC00) % 28 != 0


func _paint() -> void:
	if current.is_empty() or current["kind"] != "POCKET":
		return
	_paint_flying_ball(current["data"], clampf(_t / 0.6, 0.0, 1.0))


## 넣은 공이 사람 칸으로 날아가 붙어요
func _paint_flying_ball(data: Dictionary, k: float) -> void:
	var ball: int = int(data.get("ball", 1))
	var p: int = int(data.get("player", 0))
	var from := fly_from
	var to: Vector2 = card_spots[p] if p < card_spots.size() else card_origin + Vector2(0, card_step * p)
	var e := k * k * (3.0 - 2.0 * k)
	var pos := from.lerp(to, e) + Vector2(0, -sin(e * PI) * 120.0)
	var r := lerpf(46.0, 16.0, e)
	var base: Color = PocketballGame.BALL_COLORS[ball if ball <= 8 else ball - 8]
	_canvas.draw_circle(pos, r + 3.0, Color.WHITE)
	_canvas.draw_circle(pos, r, base)
	_canvas.draw_circle(pos, r * 0.55, Color.WHITE)
	var font := ThemeDB.fallback_font
	var size := int(r * 0.8)
	var text := str(ball)
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_canvas.draw_string(font, pos + Vector2(-tw / 2.0, size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.07, 0.07, 0.1))


func _friend_id(p: int) -> String:
	if game and p >= 0 and p < game.friends.size():
		return game.friends[p]
	return ""


static func _ease_out_back(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)

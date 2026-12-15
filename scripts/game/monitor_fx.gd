class_name MonitorFx
extends CanvasLayer
## 모니터(2번 화면) 연출: 큰 글씨 + 캐릭터 표정 + 폭죽, 공이 사람 칸으로 날아가기.
## 게임(PocketballGame)이 effect(kind, data) 로 알려 주면 줄을 세워서 하나씩 보여 줘요.
## 연출 도중에 공이 또 멈춰도 결과는 줄 서서 차례대로 나와요. 줄이 길면 조금씩 빨라져요.
##
## kind: GROUP 종류 정해짐 · POCKET 공 넣음 · FOUL 파울 · MISS 미스 · EARLY8 8번 일찍
##       EIGHT_BALL 홀 승리 · RUN_OUT · BREAK_RUN · LAST 마지막 한 명 승리 · CHAMPION 우승 · CLEAR 모두 지우기

const DURATIONS := {"GROUP": 1.4, "POCKET": 0.7, "FOUL": 1.3, "MISS": 0.9, "EARLY8": 1.5,
	"EIGHT_BALL": 2.4, "START": 2.2, "RUN_OUT": 3.0, "BREAK_RUN": 3.2, "LAST": 1.8, "CHAMPION": 4.5}
const CONFETTI := {"START": 80, "EIGHT_BALL": 90, "RUN_OUT": 130, "BREAK_RUN": 200, "LAST": 50, "CHAMPION": 220}
const GOLD := Color(1.0, 0.85, 0.3)
const RED := Color(1.0, 0.25, 0.25)
const CONFETTI_COLORS := [Color("ffd24a"), Color("ff6b6b"), Color("6ec8ff"), Color("9dff9d"), Color("ff9ff3"), Color.WHITE]

## 이름·그림을 알려 주는 게임 (PocketballGame)
var game
## 큰 글씨가 나오는 자리(차례 화면)와 화면 크기
var stage := Rect2(40, 600, 1000, 480)
var screen := Vector2(1080, 1920)
## 사람 칸 첫 줄 자리와 줄 간격 (공이 날아가 붙는 곳)
var card_origin := Vector2(100, 1320)
var card_step := 46.0
## 줄 서 있는 연출 (맨 앞이 지금 하는 것) — 시험에서 순서를 확인해요
var queue: Array[Dictionary] = []
var current: Dictionary = {}

var _canvas := Control.new()
var _t := 0.0
var _confetti: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	layer = 7  # 처음 메뉴(8)·설정(9, 10) 아래, 모니터 글씨 위
	_rng.randomize()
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
	_confetti.clear()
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
	if current.is_empty() and _confetti.is_empty():
		return
	_t += delta
	if not current.is_empty() and _t >= current["dur"]:
		current = {}
		if not queue.is_empty():
			_start(queue.pop_front())
	for c in _confetti:
		c["vel"].y += 900.0 * delta
		c["pos"] += c["vel"] * delta
		c["rot"] += c["spin"] * delta
	_confetti = _confetti.filter(func(c): return c["pos"].y < screen.y + 80.0)
	_canvas.queue_redraw()


func _start(entry: Dictionary) -> void:
	current = entry
	_t = 0.0
	var kind: String = entry["kind"]
	var data: Dictionary = entry["data"]
	var dur: float = DURATIONS.get(kind, 1.2)
	if kind == "POCKET" and int(data.get("streak", 0)) >= 2:
		dur = 1.3
	if queue.size() >= 3:
		dur *= 0.6  # 줄이 길면 빨리빨리
	current["dur"] = dur
	if CONFETTI.has(kind):
		_burst(CONFETTI[kind])


func _burst(count: int) -> void:
	var center := stage.get_center()
	for i in count:
		var angle := _rng.randf_range(-PI, 0.0)
		var speed := _rng.randf_range(300.0, 1100.0)
		_confetti.append({"pos": center, "vel": Vector2(cos(angle), sin(angle)) * speed,
			"color": CONFETTI_COLORS[_rng.randi() % CONFETTI_COLORS.size()],
			"rot": _rng.randf() * TAU, "spin": _rng.randf_range(-8.0, 8.0), "size": _rng.randf_range(10.0, 22.0)})


# ---------- 그리기 ----------

## 이 연출의 큰 글씨, 색, 표정, 작은 글씨
func describe(entry: Dictionary) -> Dictionary:
	var kind: String = entry["kind"]
	var data: Dictionary = entry["data"]
	var p: int = int(data.get("player", 0))
	var who: String = game.name_of(p) if game else "P%d" % (p + 1)
	match kind:
		"GROUP":
			var group_text := "띠공" if data.get("group", "") == "STRIPE" else "색깔공"
			return {"text": "%s은 %s!" % [who, group_text] if _has_batchim(who) else "%s는 %s!" % [who, group_text],
				"color": GOLD, "face": p, "pose": "happy", "size": 96, "sub": ""}
		"POCKET":
			var streak: int = int(data.get("streak", 0))
			return {"text": "%d연속!" % streak if streak >= 2 else "", "color": GOLD, "face": -1, "pose": "idle",
				"size": 90 + 14 * mini(streak, 8), "sub": ""}
		"FOUL":
			var next: int = int(data.get("next", -1))
			var sub := ""
			if next >= 0:
				sub = "→ %s  ★ FREE BALL" % (game.name_of(next) if game else "P%d" % (next + 1))
			return {"text": "FOUL", "color": RED, "face": p, "pose": "head", "size": 150, "sub": sub}
		"MISS":
			return {"text": "아쉬워요", "color": Color.WHITE, "face": -1, "pose": "idle", "size": 100, "sub": ""}
		"START":
			return {"text": "GAME START!", "color": GOLD, "face": p, "pose": "happy", "size": 150, "sub": "첫 브레이크는 %s!" % who}
		"EARLY8":
			return {"text": "EARLY 8…", "color": RED, "face": p, "pose": "head", "size": 140, "sub": "%s 탈락" % who}
		"EIGHT_BALL":
			return {"text": "8 BALL!", "color": GOLD, "face": p, "pose": "happy", "size": 190, "sub": "%s 홀 승리" % who}
		"RUN_OUT":
			return {"text": "RUN OUT!", "color": GOLD, "face": p, "pose": "trophy", "size": 180, "sub": "%s 한 차례에 끝!" % who}
		"BREAK_RUN":
			return {"text": "BREAK & RUN!", "color": GOLD, "face": p, "pose": "trophy", "size": 150, "sub": "%s 브레이크부터 8번까지!" % who}
		"LAST":
			return {"text": "홀 승리!", "color": GOLD, "face": p, "pose": "happy", "size": 140, "sub": "%s만 남았어요" % who}
		"CHAMPION":
			var names: PackedStringArray = []
			for w in data.get("winners", []):
				names.append(game.name_of(int(w)) if game else "P%d" % (int(w) + 1))
			return {"text": " · ".join(names), "color": GOLD, "face": -2, "pose": "trophy", "size": 130,
				"sub": "공동 우승!" if names.size() > 1 else "우승!"}
	return {"text": "", "color": Color.WHITE, "face": -1, "pose": "idle", "size": 100, "sub": ""}


## 받침 있는 이름이면 "은", 없으면 "는"
static func _has_batchim(word: String) -> bool:
	if word == "":
		return false
	var code := word.unicode_at(word.length() - 1)
	if code < 0xAC00 or code > 0xD7A3:
		return false
	return (code - 0xAC00) % 28 != 0


func _paint() -> void:
	for c in _confetti:
		_canvas.draw_set_transform(c["pos"], c["rot"], Vector2.ONE)
		_canvas.draw_rect(Rect2(-c["size"] / 2.0, -c["size"] / 4.0, c["size"], c["size"] / 2.0), c["color"])
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if current.is_empty():
		return
	var kind: String = current["kind"]
	var info := describe(current)
	var dur: float = current["dur"]
	var a := minf(clampf(_t / 0.12, 0.0, 1.0), clampf((dur - _t) / 0.25, 0.0, 1.0))
	var pop := 0.7 + 0.3 * _ease_out_back(clampf(_t / 0.28, 0.0, 1.0))
	if kind == "POCKET":
		_paint_flying_ball(current["data"], clampf(_t / 0.6, 0.0, 1.0))
		if info["text"] != "":
			_paint_banner(info, a, pop)
		return
	_canvas.draw_rect(stage, Color(0.02, 0.07, 0.04, 0.96 * a))
	_canvas.draw_rect(stage, Color(GOLD, 0.7 * a), false, 4.0)
	_paint_banner(info, a, pop)


func _paint_banner(info: Dictionary, a: float, pop: float) -> void:
	var center := stage.get_center()
	var font := ThemeDB.fallback_font
	var face: int = info["face"]
	var has_face := face != -1
	var text_y := center.y + (62.0 if has_face else 20.0)
	if has_face:
		var r := 62.0 * pop
		if face == -2:
			var winners: Array = current["data"].get("winners", [])
			for i in winners.size():
				var id := _friend_id(int(winners[i]))
				if id != "":
					var x := center.x + (i - (winners.size() - 1) / 2.0) * r * 3.2
					SeaFriends.draw(_canvas, id, Vector2(x, center.y - 92.0), r, info["pose"], _t)
		else:
			var id := _friend_id(face)
			if id != "":
				SeaFriends.draw(_canvas, id, Vector2(center.x, center.y - 92.0), r, info["pose"], _t)
	var size := int(info["size"] * pop)
	var text: String = info["text"]
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if width > stage.size.x * 0.92:
		size = int(size * stage.size.x * 0.92 / width)
	var color: Color = info["color"]
	var pos := Vector2(stage.position.x, text_y + size * 0.35)
	_canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, stage.size.x, size, 14, Color(0, 0, 0, a))
	_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, stage.size.x, size, Color(color, a))
	var sub: String = info["sub"]
	if sub != "":
		var sub_pos := Vector2(stage.position.x, pos.y + 64.0)
		_canvas.draw_string_outline(font, sub_pos, sub, HORIZONTAL_ALIGNMENT_CENTER, stage.size.x, 44, 8, Color(0, 0, 0, a))
		_canvas.draw_string(font, sub_pos, sub, HORIZONTAL_ALIGNMENT_CENTER, stage.size.x, 44, Color(1, 1, 1, a))


## 넣은 공이 사람 칸으로 날아가 붙어요
func _paint_flying_ball(data: Dictionary, k: float) -> void:
	var ball: int = int(data.get("ball", 1))
	var p: int = int(data.get("player", 0))
	var from := stage.get_center()
	var to := card_origin + Vector2(0, card_step * p)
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

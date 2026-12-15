class_name PoolView
extends Node2D
## 모니터(2번 화면) 진행 화면: 로고·홀 배지, 지금 차례 큰 캐릭터, 사람 카드, 공 15개 줄, 스코어카드.
## 글자만 줄줄이 쓰지 않고 캐릭터·공 그림·배지로 보여 줘요. 세로(1080×1920)와 가로(1920×1080) 둘 다 돼요.
## 규칙 계산은 안 해요: PocketballGame 의 값을 읽어서 그리기만 해요.

const GOLD := Color(1.0, 0.85, 0.3)
const PLAYER_COLORS := [Color(1.0, 0.45, 0.4), Color(0.45, 0.7, 1.0), Color(1.0, 0.85, 0.35), Color(0.6, 0.95, 0.55)]
const SOLID_COLOR := Color(1.0, 0.75, 0.2)
const STRIPE_COLOR := Color(0.5, 0.8, 1.0)
const POSE_SECONDS := 2.0

var game: PocketballGame
var wide := false
var screen := Vector2(1080, 1920)
## 큰 글씨(결과 글자)가 나오는 무대 (main 의 info_label 과 MonitorFx 가 같은 자리를 써요)
var stage := Rect2(40, 1522, 1000, 54)
## 작은 당구대(LiveTable)가 놓일 자리
var live_rect := Rect2(40, 282, 1000, 420)
## 사람 카드 첫 장의 공 줄 자리 (MonitorFx 가 공을 날려 붙일 곳)
var card_target := Vector2(300, 1190)
var card_step := 130.0

var _rect_turn := Rect2()
var _rect_cards: Array[Rect2] = []
var _rect_strip := Rect2()
var _title_at := Vector2()
var _badge := Rect2()
var _time := 0.0
var _count_seen := -1
## 사람 번호 -> [표정, 남은 시간]
var _poses: Dictionary = {}


func _ready() -> void:
	set_process(true)


func attach(new_game: PocketballGame) -> void:
	game = new_game
	game.effect.connect(_on_effect)


func _on_effect(kind: String, data: Dictionary) -> void:
	var p: int = int(data.get("player", -1))
	match kind:
		"CLEAR":
			_poses.clear()
		"POCKET", "GROUP", "EIGHT_BALL", "RUN_OUT", "BREAK_RUN", "LAST":
			_poses[p] = ["happy", POSE_SECONDS]
		"FOUL", "EARLY8", "MISS":
			_poses[p] = ["head", POSE_SECONDS]


## 화면 크기에 맞춰 자리를 정해요. 무대(stage)와 카드 공 자리를 돌려줄 수 있게 멤버로 남겨요.
func set_layout(new_screen: Vector2, is_wide: bool) -> void:
	screen = new_screen
	wide = is_wide
	_rect_cards.clear()
	var count := 4
	if game != null:
		count = clampi(game.player_count, 1, 4)
	if not wide:
		_title_at = Vector2(0, 108)
		_badge = Rect2(380, 150, 320, 70)
		live_rect = Rect2(40, 282, 1000, 420)
		_rect_turn = Rect2(40, 722, 1000, 420)
		stage = Rect2(40, 1522, 1000, 54)
		var gap := 24.0
		var w := minf(320.0, (1000.0 - gap * (count - 1)) / count)
		var x0 := 540.0 - (w * count + gap * (count - 1)) / 2.0
		for i in count:
			_rect_cards.append(Rect2(x0 + i * (w + gap), 1160, w, 352))
		_rect_strip = Rect2(30, 1582, 1020, 100)
		card_step = w + gap
	else:
		_title_at = Vector2(40, 84)
		_badge = Rect2(1540, 28, 340, 70)
		live_rect = Rect2(30, 110, 880, 445)
		_rect_turn = Rect2(930, 110, 960, 445)
		stage = Rect2(30, 908, 1860, 40)
		for i in count:
			_rect_cards.append(Rect2(30 + (i % 2) * 940, 566 + (i / 2) * 124, 920, 114))
		_rect_strip = Rect2(30, 822, 1860, 80)
		card_step = 124.0
	card_target = _card_balls_origin(0)
	queue_redraw()


## 사람 카드마다 넣은 공이 날아와 붙을 자리
func card_spots() -> Array:
	var spots: Array = []
	for i in _rect_cards.size():
		spots.append(_card_balls_origin(i))
	return spots


## 인원이 바뀌면 카드 수가 달라지니 자리를 다시 잡아요 (main 이 MonitorFx 에도 알려요)
signal layout_changed

func _process(delta: float) -> void:
	_time += delta
	if game != null and game.player_count != _count_seen:
		_count_seen = game.player_count
		set_layout(screen, wide)
		layout_changed.emit()
	for p in _poses.keys():
		_poses[p][1] -= delta
		if _poses[p][1] <= 0.0:
			_poses.erase(p)
	queue_redraw()


func _text(at: Vector2, width: float, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER, outline := 8) -> void:
	var font := ThemeDB.fallback_font
	if outline > 0:
		draw_string_outline(font, at, text, align, width, size, outline, Color(0, 0, 0, 0.85))
	draw_string(font, at, text, align, width, size, color)


func _panel(rect: Rect2, fill: Color, border: Color, border_width := 3, radius := 22) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	draw_style_box(box, rect)


func _pose_of(p: int) -> String:
	if game.rules.eliminated[p]:
		return "head"
	if _poses.has(p):
		return _poses[p][0]
	return "idle"


func _kind_name(group: String) -> String:
	return {"SOLID": "색깔공 1~7", "STRIPE": "띠공 9~15"}.get(group, "아직 안 정해졌어요")


func _kind_color(group: String) -> Color:
	return {"SOLID": SOLID_COLOR, "STRIPE": STRIPE_COLOR}.get(group, Color(0.75, 0.75, 0.75))


## 배지 (둥근 알약 + 글자)
func _pill(rect: Rect2, text: String, color: Color, size: int) -> void:
	_panel(rect, Color(color.r * 0.25, color.g * 0.25, color.b * 0.25, 0.9), color, 3, int(rect.size.y / 2.0))
	_text(Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + size * 0.36), rect.size.x, text, size, color, HORIZONTAL_ALIGNMENT_CENTER, 4)


func _ball(n: int, center: Vector2, r: float, alpha := 1.0) -> void:
	BallArt.draw(self, n, center, r, alpha, Callable(), 1.0)


func _card_balls_origin(i: int) -> Vector2:
	if i >= _rect_cards.size():
		return Vector2(300, 1190)
	var rc := _rect_cards[i]
	if not wide:
		return Vector2(rc.get_center().x, rc.position.y + 284.0)
	return Vector2(rc.position.x + 250, rc.position.y + rc.size.y - 30)


func _draw() -> void:
	if game == null:
		return
	_draw_header()
	_draw_turn()
	for i in _rect_cards.size():
		_draw_card(i)
	_draw_strip()


func _draw_header() -> void:
	var title_width := screen.x if not wide else 900.0
	var align := HORIZONTAL_ALIGNMENT_CENTER if not wide else HORIZONTAL_ALIGNMENT_LEFT
	var shine := 0.85 + 0.15 * sin(_time * 2.0)
	_text(_title_at, title_width, "포켓볼 퍼팅", 84 if not wide else 70, Color(GOLD.r * shine, GOLD.g * shine, GOLD.b * 0.9), align, 12)
	# 작은 당구공 두 개로 로고 꾸미기
	var title_center_x := screen.x / 2.0 if not wide else 480.0
	var gap := 330.0 if not wide else 300.0
	if not wide:
		_ball(8, Vector2(title_center_x - gap, _title_at.y - 28), 34)
		_ball(9, Vector2(title_center_x + gap, _title_at.y - 28), 34)
	else:
		_ball(8, Vector2(title_center_x + 250.0, _title_at.y - 22), 30)
	var hole := game.game_match.hole
	_pill(_badge, "홀 %d / %d" % [hole, PoolMatch.HOLES], GOLD, 44)


func _draw_turn() -> void:
	var rules := game.rules
	var cur := rules.current
	var done := game.phase == "DONE"
	var color: Color = PLAYER_COLORS[cur]
	var glow := 0.5 + 0.5 * sin(_time * 3.0)
	var rc := _rect_turn
	_panel(rc.grow(4), Color(GOLD, 0.0), Color(GOLD, 0.15 + 0.25 * glow), 8, 34)
	_panel(rc, Color(0.03, 0.06, 0.05, 0.9), Color(GOLD, 0.8), 4, 30)
	var face_r := minf(rc.size.y * 0.3, rc.size.x * 0.14)
	var face_c := Vector2(rc.position.x + 40.0 + face_r, rc.position.y + rc.size.y * 0.5 + 8.0)
	draw_circle(face_c, face_r * 1.15, Color(color, 0.14))
	SeaFriends.draw(self, game.friends[cur] if cur < game.friends.size() else "penguin", face_c, face_r, _pose_of(cur), _time)
	var tx := face_c.x + face_r + 36.0
	var tw := rc.end.x - tx - 24.0
	var font := ThemeDB.fallback_font
	var name_text := game.name_of(cur)
	var name_size := 78 if not wide else 70
	_text(Vector2(tx, rc.position.y + 100), tw, name_text, name_size, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 10)
	var name_w := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	var solo := game.player_count == 1
	var group: String = rules.groups[cur]
	var pill_x := minf(tx + name_w + 24.0, rc.end.x - 230.0)
	_pill(Rect2(pill_x, rc.position.y + 46, 200, 62), _kind_short(group), _kind_color(group), 36)
	# 금색 한 줄: 차례 안내
	var mine: Array[int] = []
	for n in rules.on_table:
		if group != "NONE" and n != 8 and EightBallRules.group_of(n) == group:
			mine.append(n)
	var can8: bool = group != "NONE" and rules.can_hit_eight(cur)
	var line := ""
	if solo:
		line = "%d번째 샷" % (rules.shots[0] + 1)
	elif not rules.broken:
		line = "차례! 힘차게 브레이크!"
	elif group == "NONE":
		line = "차례! 아무 공이나 넣어 봐요"
	elif can8:
		line = "차례! 이제 8번 공이에요"
	else:
		line = "차례! 내 공 %d개 남았어요" % mine.size()
	_text(Vector2(tx, rc.position.y + 160), tw, line, 42 if not wide else 38, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 7)
	# 칩: 브레이크 / 프리볼
	var chip_x := tx
	var chip_y := rc.position.y + 184.0
	if not rules.broken:
		_pill(Rect2(chip_x, chip_y, 200, 50), "브레이크!", GOLD, 30)
		chip_x += 216.0
	if rules.free_ball:
		_pill(Rect2(chip_x, chip_y, 260, 50), "★ 프리볼", Color(1.0, 0.5, 0.75), 30)
	# 내 공 줄 (들어간 공은 흐리게). 내 종류를 다 넣었으면 8번 공 하나만 크게 빛나요.
	var row_y := rc.position.y + rc.size.y * 0.68
	if can8:
		var pulse := 1.0 + 0.1 * sin(_time * 5.0)
		draw_circle(Vector2(tx + 70.0, row_y), 70.0 * pulse, Color(GOLD, 0.2))
		draw_circle(Vector2(tx + 70.0, row_y), 54.0 * pulse, Color(GOLD, 0.25))
		_ball(8, Vector2(tx + 70.0, row_y), 46.0 * pulse)
	elif group == "NONE":
		var all: Array[int] = []
		for n in rules.on_table:
			if n != 8:
				all.append(n)
		var rr := minf(24.0, tw / maxf(1.0, all.size()) / 2.15)
		for i in all.size():
			_ball(all[i], Vector2(tx + rr + i * rr * 2.15, row_y), rr)
	else:
		var seven: Array = range(1, 8) if group == "SOLID" else range(9, 16)
		var rr := minf(34.0, tw / 7.0 / 2.15)
		for i in seven.size():
			_ball(seven[i], Vector2(tx + rr + i * rr * 2.15, row_y), rr, 1.0 if rules.on_table.has(seven[i]) else 0.2)
	var hint := ""
	if group != "NONE" and not can8 and not solo:
		hint = "다 넣으면 8번 도전!"
	elif can8:
		hint = "8번 공을 넣으면 홀 승리!"
	elif group == "NONE" and rules.broken and not solo:
		hint = "처음 넣은 공이 내 종류가 돼요"
	if hint != "":
		_text(Vector2(tx, rc.end.y - 32.0), tw, hint, 34, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_LEFT, 5)
	# 연속으로 넣으면 오른쪽 위에 기울어진 큰 글씨
	if rules.streak >= 2 and not done:
		var pop := 1.0 + 0.06 * sin(_time * 8.0)
		var at := Vector2(rc.end.x - 340.0, rc.position.y + 28.0)
		draw_set_transform(at, -0.2, Vector2(pop, pop))
		_text(Vector2(4, 8), 300, "%d연속!" % rules.streak, 96, Color(1.0, 0.55, 0.15), HORIZONTAL_ALIGNMENT_CENTER, 14)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for k in 4:
			var a := _time * 2.0 + k * 1.6
			draw_circle(at + Vector2(cos(a) * 130.0, sin(a * 1.3) * 50.0 + 10.0), 5.0 + 3.0 * sin(a * 3.0), Color(1.0, 0.95, 0.5, 0.8))


func _kind_short(group: String) -> String:
	return {"SOLID": "색깔공", "STRIPE": "띠공", "NONE": "아직"}[group]


func _draw_card(i: int) -> void:
	if wide:
		_draw_card_wide(i)
	else:
		_draw_card_tall(i)


## 세로 화면 사람 카드: 캐릭터 · 이름 · 종류 배지 · 넣은 공 · ★ 점수 (지금 차례는 금색 두꺼운 빛 테두리)
func _draw_card_tall(i: int) -> void:
	var rules := game.rules
	var rc := _rect_cards[i]
	var color: Color = PLAYER_COLORS[i]
	var current := i == rules.current and game.phase != "DONE"
	var out: bool = rules.eliminated[i]
	var glow := 0.5 + 0.5 * sin(_time * 4.0)
	if current and not out:
		_panel(rc.grow(6), Color(GOLD, 0.0), Color(GOLD, 0.3 + 0.35 * glow), 10, 30)
	_panel(rc, Color(0.03, 0.03, 0.03, 0.88), Color(GOLD if current else color, 0.95 if current else 0.4), 5 if current else 2, 26)
	var fr := minf(rc.size.x * 0.25, 60.0)
	var fc := Vector2(rc.get_center().x, rc.position.y + 22.0 + fr)
	SeaFriends.draw(self, game.friends[i] if i < game.friends.size() else "penguin", fc, fr, _pose_of(i), _time)
	_text(Vector2(rc.position.x, rc.position.y + 22.0 + fr * 2.0 + 44.0), rc.size.x, game.name_of(i), 42, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 7)
	var group: String = rules.groups[i]
	var kind_y := rc.position.y + 22.0 + fr * 2.0 + 56.0
	_pill(Rect2(rc.get_center().x - 70.0, kind_y, 140, 42), {"SOLID": "색깔공", "STRIPE": "띠공", "NONE": "아직"}[group], _kind_color(group), 30)
	# 넣은 공을 작은 공 그림으로
	var got: Array = game.pocketed_by_player[i] if i < game.pocketed_by_player.size() else []
	var br := minf(17.0, (rc.size.x - 24.0) / 7.0 / 2.2)
	var row_w := (mini(got.size(), 7) - 1) * br * 2.2
	var origin := _card_balls_origin(i)
	if got.is_empty():
		_text(Vector2(rc.position.x, origin.y + 8.0), rc.size.x, "아직 없어요", 28, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, 0)
	for k in mini(got.size(), 7):
		_ball(got[k], Vector2(origin.x - row_w / 2.0 + k * br * 2.2, origin.y), br)
	# ★ 점수 (여러 명이면 이긴 홀 수, 혼자면 타수)
	var solo := game.player_count == 1
	var score_text := str(rules.shots[0]) if solo else str(game.game_match.scores[i])
	_text(Vector2(rc.position.x, rc.end.y - 14.0), rc.size.x, ("타수 " if solo else "★ ") + score_text, 52, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 8)
	if rules.free_ball and current and not out:
		_pill(Rect2(rc.end.x - 208.0, rc.position.y - 22.0, 224, 44), "★ FREE BALL", Color(1.0, 0.45, 0.72), 28)
	if out:
		_panel(rc, Color(0, 0, 0, 0.55), Color(0.5, 0.5, 0.5, 0.5), 2, 26)
		_pill(Rect2(rc.get_center().x - 65.0, rc.position.y + 8.0, 130, 44), "탈락", Color(0.8, 0.8, 0.8), 28)


func _draw_card_wide(i: int) -> void:
	var rules := game.rules
	var rc := _rect_cards[i]
	var color: Color = PLAYER_COLORS[i]
	var current := i == rules.current
	var out: bool = rules.eliminated[i]
	var glow := 0.5 + 0.5 * sin(_time * 4.0)
	var border := Color(color, 0.95 if current else 0.4)
	if current and not out:
		_panel(rc.grow(5), Color(color, 0.0), Color(color, 0.25 + 0.35 * glow), 8, 26)
	_panel(rc, Color(color.r * 0.14, color.g * 0.14, color.b * 0.14, 0.88), border, 4 if current else 2, 22)
	var fr := rc.size.y * 0.38
	var fc := Vector2(rc.position.x + fr + 16.0, rc.get_center().y)
	SeaFriends.draw(self, game.friends[i] if i < game.friends.size() else "penguin", fc, fr, _pose_of(i), _time)
	var tx := fc.x + fr + 18.0
	_text(Vector2(tx, rc.position.y + 46), 260, game.name_of(i), 38, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 6)
	var group: String = rules.groups[i]
	_pill(Rect2(tx + 170.0 if not wide else tx + 150.0, rc.position.y + 12, 190, 42), {"SOLID": "색깔공", "STRIPE": "띠공", "NONE": "미정"}[group], _kind_color(group), 26)
	# 넣은 공을 작은 공 그림으로
	var got: Array = game.pocketed_by_player[i] if i < game.pocketed_by_player.size() else []
	var br := 17.0
	var origin := Vector2(tx + br, rc.end.y - 30.0)
	if got.is_empty():
		_text(Vector2(tx, rc.end.y - 18.0), 300, "아직 못 넣었어요", 24, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_LEFT, 0)
	for k in mini(got.size(), 9):
		_ball(got[k], origin + Vector2(k * br * 2.2, 0), br)
	# 점수 (여러 명일 때 홀 점수, 혼자일 때 타수)
	var solo := game.player_count == 1
	var score_text := str(rules.shots[0]) if solo else str(game.game_match.scores[i])
	var sc := Vector2(rc.end.x - 60.0, rc.get_center().y)
	draw_circle(sc, 40.0, Color(GOLD, 0.18))
	draw_arc(sc, 40.0, 0.0, TAU, 40, GOLD, 4.0, true)
	_text(Vector2(sc.x - 40.0, sc.y + 16.0), 80, score_text, 46, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6)
	_text(Vector2(sc.x - 60.0, sc.y + 62.0), 120, "타수" if solo else "점수", 20, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, 0)
	if rules.free_ball and current and not out:
		_pill(Rect2(rc.end.x - 270.0, rc.position.y + 8, 140, 36), "★ 프리볼", Color(1.0, 0.95, 0.5), 20)
	if out:
		_panel(rc, Color(0, 0, 0, 0.55), Color(0.5, 0.5, 0.5, 0.5), 2, 22)
		_pill(Rect2(rc.end.x - 250.0, rc.get_center().y - 22.0, 130, 44), "탈락", Color(1.0, 0.4, 0.4), 28)


## 공 15개 줄: 매트와 같은 공 그림. 들어간 공은 흐리게.
func _draw_strip() -> void:
	var rc := _rect_strip
	_panel(rc, Color(0, 0, 0, 0.4), Color(GOLD, 0.35), 2, 24)
	var tall := rc.size.y > 90.0
	if tall:
		_text(Vector2(rc.position.x, rc.position.y + 34.0), rc.size.x, "당구대에 남은 공", 30, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, 4)
	var r := minf(rc.size.y * (0.27 if tall else 0.36), (rc.size.x - 40.0) / 15.0 / 2.15)
	var step := (rc.size.x - 2.0 * r - 30.0) / 14.0
	for n in range(1, 16):
		var c := Vector2(rc.position.x + 15.0 + r + (n - 1) * step, rc.get_center().y + (16.0 if tall else 0.0))
		var alive: bool = game.rules.on_table.has(n)
		_ball(n, c, r, 1.0 if alive else 0.18)

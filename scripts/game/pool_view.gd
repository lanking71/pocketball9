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
var stage := Rect2(40, 780, 1000, 320)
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
		_badge = Rect2(380, 132, 320, 70)
		_rect_turn = Rect2(40, 262, 1000, 430)
		stage = Rect2(40, 708, 1000, 300)
		for i in count:
			_rect_cards.append(Rect2(40, 1030 + i * 124, 1000, 114))
		_rect_strip = Rect2(40, 1545, 1000, 80)
		card_step = 124.0
	else:
		_title_at = Vector2(40, 84)
		_badge = Rect2(1540, 28, 340, 70)
		_rect_turn = Rect2(30, 118, 640, 520)
		stage = Rect2(700, 118, 1190, 250)
		for i in count:
			_rect_cards.append(Rect2(700 + (i % 2) * 600, 390 + (i / 2) * 128, 590, 118))
		_rect_strip = Rect2(30, 665, 1860, 86)
		card_step = 128.0
	card_target = _card_balls_origin(0)
	queue_redraw()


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
	return Vector2(rc.position.x + 250, rc.position.y + rc.size.y - 30)


func _draw() -> void:
	if game == null:
		return
	_draw_header()
	if game.phase == "SCORECARD" or game.phase == "DONE":
		_draw_scorecard()
	else:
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
	var color: Color = PLAYER_COLORS[cur]
	var glow := 0.5 + 0.5 * sin(_time * 3.0)
	_panel(_rect_turn, Color(color.r * 0.16, color.g * 0.16, color.b * 0.16, 0.88), Color(color, 0.55 + 0.4 * glow), 5, 30)
	var rc := _rect_turn
	var face_r := minf(rc.size.y * 0.24, rc.size.x * 0.16)
	var face_c := Vector2(rc.position.x + face_r + 40.0, rc.position.y + 36.0 + face_r * 1.1)
	draw_circle(face_c, face_r * 1.12, Color(color, 0.16))
	SeaFriends.draw(self, game.friends[cur] if cur < game.friends.size() else "penguin", face_c, face_r, _pose_of(cur), _time)
	var tx := face_c.x + face_r + 36.0
	var tw := rc.end.x - tx - 24.0
	var name_size := 76 if not wide else 66
	var solo := game.player_count == 1
	_text(Vector2(tx, rc.position.y + 84), tw, "%s 차례" % game.name_of(cur) if not solo else game.name_of(cur), name_size, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 10)
	var sub := "%d번째 샷" % (rules.shots[0] + 1) if solo else "%d번 선수" % (cur + 1)
	_text(Vector2(tx, rc.position.y + 138), tw, sub, 38, color, HORIZONTAL_ALIGNMENT_LEFT, 6)
	var group: String = rules.groups[cur]
	_pill(Rect2(tx, rc.position.y + 160, minf(tw, 430.0), 64), _kind_name(group), _kind_color(group), 38)
	# 칩: 브레이크 / 프리볼 / 연속
	var chip_x := tx
	var chip_y := rc.position.y + 240.0
	if not rules.broken:
		_pill(Rect2(chip_x, chip_y, 220, 54), "브레이크!", GOLD, 32)
		chip_x += 236.0
	if rules.free_ball:
		_pill(Rect2(chip_x, chip_y, 270, 54), "★ 프리볼", Color(1.0, 0.95, 0.5), 32)
		chip_x += 286.0
	if rules.streak >= 2:
		_pill(Rect2(chip_x, chip_y, 220, 54), "%d연속!" % rules.streak, Color(1.0, 0.6, 0.3), 32)
	# 남은 내 공 줄
	var row_y := rc.end.y - 74.0
	_text(Vector2(rc.position.x + 24.0, row_y - 36.0), 300, "남은 내 공" if group != "NONE" else "남은 공", 30, Color(0.85, 0.92, 1.0), HORIZONTAL_ALIGNMENT_LEFT, 5)
	var mine: Array[int] = []
	for n in rules.on_table:
		if group == "NONE" or EightBallRules.group_of(n) == group or (n == 8 and rules.can_hit_eight(cur)):
			if n != 8 or group != "NONE":
				mine.append(n)
	var r := minf(30.0, (rc.size.x - 60.0) / maxf(1.0, mine.size()) / 2.1)
	for i in mine.size():
		_ball(mine[i], Vector2(rc.position.x + 36.0 + r + i * r * 2.15, row_y + 10.0), r)
	if mine.is_empty():
		_text(Vector2(rc.position.x + 24.0, row_y + 22.0), 400, "모두 넣었어요!", 36, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 6)


func _draw_card(i: int) -> void:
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
	_panel(rc, Color(0, 0, 0, 0.35), Color(GOLD, 0.35), 2, 20)
	var r := minf(rc.size.y * 0.36, (rc.size.x - 40.0) / 15.0 / 2.15)
	var step := (rc.size.x - 2.0 * r - 30.0) / 14.0
	for n in range(1, 16):
		var c := Vector2(rc.position.x + 15.0 + r + (n - 1) * step, rc.get_center().y)
		var alive: bool = game.rules.on_table.has(n)
		_ball(n, c, r, 1.0 if alive else 0.18)


func _draw_scorecard() -> void:
	var m := game.game_match
	var rc := Rect2(_rect_turn.position, Vector2(_rect_turn.size.x, _rect_turn.size.y))
	var done := game.phase == "DONE"
	_panel(rc, Color(0.1, 0.08, 0.02, 0.88), Color(GOLD, 0.8), 5, 30)
	var win: int = game.last_hole_winner
	if done:
		var winners := m.winners()
		var shown := winners if not winners.is_empty() else [0]
		for k in shown.size():
			var cx := rc.get_center().x + (k - (shown.size() - 1) / 2.0) * 240.0
			SeaFriends.draw(self, game.friends[shown[k]] if shown[k] < game.friends.size() else "penguin", Vector2(cx, rc.position.y + 150.0), 90.0, "trophy", _time)
		var names := ", ".join(shown.map(func(w): return game.name_of(w)))
		var head := "9홀 끝!" if game.player_count == 1 else ("공동 우승" if shown.size() > 1 else "우승")
		_text(Vector2(rc.position.x, rc.position.y + 308.0), rc.size.x, "%s %s" % [head, names], 56, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 10)
		if game.player_count == 1:
			_text(Vector2(rc.position.x, rc.position.y + 350.0), rc.size.x, "총 %d타 · 최고 기록 %d타" % [m.solo_total_shots, game.best_solo], 36, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 6)
	else:
		var wid: int = win if win >= 0 else 0
		SeaFriends.draw(self, game.friends[wid] if wid < game.friends.size() else "penguin", Vector2(rc.get_center().x, rc.position.y + 140.0), 90.0, "happy", _time)
		var text := "%d홀 끝" % m.hole if game.player_count == 1 else "%d홀 끝 · %s 승리" % [m.hole, game.name_of(wid)]
		_text(Vector2(rc.position.x, rc.position.y + 290.0), rc.size.x, text, 54, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 10)
	# 9홀 칸: 이긴 캐릭터 얼굴
	var cell := minf(70.0, (rc.size.x - 60.0) / 9.0)
	var y := rc.end.y - 70.0
	for h in PoolMatch.HOLES:
		var c := Vector2(rc.position.x + 30.0 + cell / 2.0 + h * (rc.size.x - 60.0) / 9.0, y)
		draw_circle(c, cell * 0.44, Color(1, 1, 1, 0.08))
		if h < m.hole_winners.size():
			var w: int = m.hole_winners[h]
			if game.player_count > 1 and w < game.friends.size():
				SeaFriends.draw(self, game.friends[w], c, cell * 0.4, "idle", 0.0)
			else:
				_text(Vector2(c.x - 20.0, c.y + 14.0), 40, "✓", 36, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 0)
		else:
			_text(Vector2(c.x - 20.0, c.y + 14.0), 40, str(h + 1), 28, Color(1, 1, 1, 0.3), HORIZONTAL_ALIGNMENT_CENTER, 0)
	for i in _rect_cards.size():
		_draw_card(i)

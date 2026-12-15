class_name PocketballGame
extends MatGame
## 포켓볼 퍼팅: 매트에 당구대와 세모 랙 15개를 그리고, 공이 멈춘 자리가 어느 당구공인지 판정해요.
## 단계 3: 8볼 규칙(종류·차례·파울·8번·9홀 점수)을 EightBallRules / PoolMatch 로 붙였어요.
## 이 파일은 "그리기 + 규칙 결과를 글자와 움직임으로 바꾸기" 를 맡아요.

## 모니터에 알릴 일이 생겼어요. text 가 비어 있지 않으면 결과 글자로 보여 줘요.
signal monitor_changed(text: String)

## 진짜 당구공 색 (1~7, 8). 9~15 는 1~7 과 같은 색 + 흰 띠.
const BALL_COLORS := {
	1: Color(1.0, 0.85, 0.1), 2: Color(0.1, 0.3, 0.85), 3: Color(0.9, 0.1, 0.1),
	4: Color(0.5, 0.15, 0.7), 5: Color(1.0, 0.5, 0.05), 6: Color(0.05, 0.6, 0.25),
	7: Color(0.5, 0.15, 0.1), 8: Color(0.04, 0.04, 0.04)}
const FELT_COLOR := Color(0.03, 0.27, 0.12)
const LINE_COLOR := Color.WHITE
const CIRCLE_POINTS := 40
const SCATTER_SECONDS := 1.0
const SINK_SECONDS := 0.6
const X_SECONDS := 1.5
## 가짜 볼트래커(tools/mock_golf_tracker.py)가 읽는 공 자리 파일 이름
const MOCK_FILE := "mock_balls.json"
const GROUP_NAMES := {"NONE": "아직", "SOLID": "색깔공", "STRIPE": "띠공"}
const PLAYER_COLORS := [Color("#ffd24a"), Color("#6ec8ff"), Color("#ff8a8a"), Color("#9dff9d")]

var table := PoolTable.new()
## 지금 당구대 위 공들 (번호 -> mm 자리). 이미 들어간 공은 없어요. 판정은 이걸로 해요.
var balls: Dictionary = {}
## 이번 홀에서 들어간 공 번호들
var pocketed: Array[int] = []
## 한 게임 (9홀, 점수, 홀 규칙)
var game_match := PoolMatch.new(2)
## 사람 수 (1~4)
var player_count := 2
## "PLAY" 치는 중 / "SCORECARD" 홀 끝 스코어카드 / "DONE" 9홀 끝
var phase := "PLAY"
## 스코어카드를 보여 주는 시간 (초). 시험에서는 짧게 해요.
var scorecard_seconds := 5.0
## 게임 설정 (난이도, 초보 모드, 연속 제한, 프리볼 방식)
var settings := PocketSettings.new()
## 마지막으로 멈춘 자리 (mm). 다음 공까지 흰 점으로 남겨요.
var last_stop := Vector2.INF
## 시험용: 0보다 크면 브레이크 때 이 씨앗을 써요 (아니면 무작위)
var forced_seed := 0
## 시험용: null 이 아니면 브레이크로 들어갈 공 목록 (들어간 순서)을 이걸로 정해요
var forced_break: Variant = null
## 혼자 칠 때 9홀 총 타수 최고 기록 (0 = 아직 없음)
var best_solo := 0
## 마지막 홀의 승자들 (스코어카드 글자용)
var last_hole_winner := -1
var pockets_by_player: Array[int] = []
var rules: EightBallRules:
	get:
		return game_match.rules
var broken: bool:
	get:
		return game_match.rules.broken

var _rng := RandomNumberGenerator.new()
## 공이 움직이는 연출 (아래는 그림용이고 판정에는 안 써요)
var _scatter_from: Dictionary = {}
var _scatter_t := 1.0
var _ghosts: Dictionary = {}    ## 흩어지는 동안 보이다가 곧 포켓으로 들어갈 공 (번호 -> 자리)
var _sinking: Dictionary = {}   ## 포켓으로 굴러가는 공 (번호 -> {from, to, k})
var _tweens: Array[Tween] = []
var _phase_tween: Tween
var _mat_seen := Vector2.ZERO
var _pulse := 0.0
var _x_ball := 0


func _init() -> void:
	_rng.randomize()


func _ready() -> void:
	settings.load_saved()
	player_count = clampi(int(SettingsStore.get_value("pocketball", "players", 2)), 1, 4)
	best_solo = int(SettingsStore.get_value("pocketball", "best_solo", 0))
	reset()


func title() -> String:
	return "포켓볼 퍼팅"


## 처음부터 (R 키, 다시 하기, 인원 바꾸기)
func reset() -> void:
	if _phase_tween and _phase_tween.is_valid():
		_phase_tween.kill()
	phase = "PLAY"
	last_stop = Vector2.INF
	game_match.start(player_count, settings.beginner)
	_apply_rule_options()
	_new_rack()
	queue_redraw()
	monitor_changed.emit("")


## 설정 값을 규칙(EightBallRules)에 넣어요
func _apply_rule_options() -> void:
	rules.beginner_mode = settings.beginner
	rules.max_streak = settings.max_streak()
	rules.free_anywhere = settings.free_anywhere()


## 설정 하나를 바꿔요 (F2 설정 화면). 난이도는 브레이크 전이면 바로, 홀 도중이면 다음 홀부터.
func set_setting(key: String, value: int) -> void:
	if not settings.set_value(key, value):
		return
	_settings_changed(key)


## 터치 버튼: 다음 값으로
func cycle_setting(key: String) -> void:
	settings.cycle(key)
	_settings_changed(key)


func _settings_changed(key: String) -> void:
	_apply_rule_options()
	var note := ""
	if key == "difficulty":
		if phase == "PLAY" and not rules.broken:
			_new_rack()
			note = "공 크기가 바뀌었어요 (%s)" % PocketSettings.DIFFICULTIES[settings.difficulty]["name"]
		else:
			note = "난이도는 다음 홀부터 바뀌어요 (%s)" % PocketSettings.DIFFICULTIES[settings.difficulty]["name"]
	queue_redraw()
	monitor_changed.emit(note)


## 모니터 위쪽 작은 글자
func settings_text() -> String:
	return settings.summary()


func relayout() -> void:
	var mat := mapping.mat_mm if mapping != null else PoolTable.REF_MAT
	if mat != _mat_seen:
		reset()  # 매트 크기가 바뀔 때만 처음부터 (C 맞추기로는 공 자리가 안 바뀌어요)
	queue_redraw()


## 사람 수를 바꾸면 처음부터 새로 시작해요 (터치 메뉴)
func set_player_count(count: int) -> void:
	player_count = clampi(count, 1, 4)
	SettingsStore.set_values("pocketball", {"players": player_count})
	reset()
	monitor_changed.emit("%d명으로 시작해요. 첫 번째 사람, 공을 쳐서 브레이크!" % player_count if player_count > 1
		else "혼자 연습해요. 공을 쳐서 브레이크!")


## 그만두기 (처음 메뉴가 생기기 전까지는 처음부터 다시)
func quit_match() -> void:
	reset()
	monitor_changed.emit("그만뒀어요. 새로 시작해요. 공을 쳐서 브레이크!")


func _new_rack() -> void:
	_stop_animations()
	_mat_seen = mapping.mat_mm if mapping != null else PoolTable.REF_MAT
	table = PoolTable.new(_mat_seen, settings.radius())
	balls = table.rack_positions()
	pocketed.clear()
	pockets_by_player.clear()
	for i in player_count:
		pockets_by_player.append(0)
	_x_ball = 0
	_save_balls()


func _stop_animations() -> void:
	for tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	_scatter_from.clear()
	_scatter_t = 1.0
	_ghosts.clear()
	_sinking.clear()


static func player_name(p: int) -> String:
	return "P%d" % (p + 1)


## 멈춘 자리가 볼트래커 홀컵 자리인지 (HOLE_IN 은 main 까지 "그 자리에 멈춤" 으로만 넘어와요)
func _in_hole(mm: Vector2) -> bool:
	if mapping == null:
		return false
	for hole in mapping.holes:
		if mm.distance_to(Vector2(float(hole["x_mm"]), float(hole["y_mm"]))) <= MatMapping.HOLE_RADIUS_MM:
			return true
	return false


func ball_stopped(_point: Vector2, mm: Vector2) -> Dictionary:
	if phase != "PLAY":
		return {"text": "", "hit": false}
	_snap_animations()
	last_stop = mm
	queue_redraw()
	var kind := "HOLE" if _in_hole(mm) else ""
	var n := table.hit_test(mm, balls)
	if kind == "" and n == -1:
		kind = "OUT"
	var events: Array
	var broke := false
	if kind != "":
		events = rules.shot(0, kind)
	elif not rules.broken:
		var area := table.rack_area()
		var legal: bool = n > 0 or mm.distance_to(area["center"]) <= area["radius"]
		var numbers: Array = balls.keys()
		numbers.sort()
		var going: Array = forced_break if forced_break != null else rules.roll_break(_rng, numbers, legal)
		events = rules.break_shot(legal, going)
		_scatter_for(events)
		broke = true
	else:
		events = rules.shot(n, "")
		for e in events:
			if e["type"] == "POCKET":
				_pocket(e["ball"], e["player"])
	return _finish_events(events, broke)


func ball_lost() -> Dictionary:
	if phase != "PLAY":
		return {"text": "", "hit": false}
	_snap_animations()
	var events := rules.shot(0, "LOST")
	return _finish_events(events, false)


## 규칙 이벤트 -> 모니터 글자와 홀 끝 처리
func _finish_events(events: Array, broke: bool) -> Dictionary:
	var lines: PackedStringArray = []
	var hit := false
	var pocket_count := 0
	for e in events:
		if e["type"] == "POCKET" and e["ball"] != 8:
			pocket_count += 1
	if broke:
		var legal_text := "브레이크! 공이 흩어졌어요"
		lines.append(legal_text + (" (포켓에 %d개)" % pocket_count if pocket_count > 0 else " (들어간 공 없음)"))
		hit = true
	var winner := -1
	var failed := false
	var streak_stop := false
	for e in events:
		if e["type"] == "STREAK_LIMIT":
			streak_stop = true
	for e in events:
		var p: int = e.get("player", 0)
		match e["type"]:
			"POCKET":
				if e["ball"] == 8:
					lines.append("8번! %s 홀 승리" % player_name(p) if player_count > 1 else "8번! 홀 끝")
					hit = true
				elif not broke:
					lines.append("%d번 들어감!" % e["ball"] + ("" if streak_stop else " 계속"))
					hit = true
			"GROUP_SET":
				lines.append("%s %s!" % [player_name(p), GROUP_NAMES[e["group_set"]]] if player_count > 1
					else "%s 으로 정해졌어요!" % GROUP_NAMES[e["group_set"]])
			"FOUL":
				lines.append(_foul_text(e["kind"]))
			"FREE_BALL":
				lines.append("→ %s 프리볼" % player_name(p) + (" (어디서든 OK)" if rules.free_anywhere else ""))
			"STREAK_LIMIT":
				lines.append("연속 %d번! 다음 사람" % e["count"])
			"FREE_RETRY":
				lines.append("프리볼! 한 번 더 쳐요")
			"MISS":
				lines.append("미스 (아무 공도 안 맞음)")
			"TURN":
				if not (e["player"] == rules.current and lines.size() > 0 and lines[-1].begins_with("→")):
					lines.append("→ %s 차례" % player_name(e["player"]))
			"ELIMINATED":
				if e["reason"] == "EARLY_EIGHT":
					_show_x()
					lines.append("8번 일찍… %s 탈락" % player_name(p))
				else:
					lines.append("앗, 브레이크에 8번이! %s 탈락" % player_name(p))
			"HOLE_WIN":
				winner = p
				if lines.is_empty() or not lines[-1].begins_with("8번!"):
					lines.append("%s 만 남았어요! 홀 승리" % player_name(p))
			"HOLE_FAIL":
				failed = true
				_show_x()
				lines.append("8번 일찍… 다시 해 보세요")
	_save_balls()
	monitor_changed.emit("")
	if winner >= 0:
		_end_hole(winner)
	elif failed:
		_retry_hole()
	return {"text": "\n".join(lines), "hit": hit}


func _foul_text(kind: String) -> String:
	match kind:
		"OUT":
			return "파울 (당구대 밖)"
		"LOST":
			return "파울 (매트 밖)"
		"HOLE":
			return "파울 (홀컵)"
		"WRONG_GROUP":
			return "파울 (다른 종류 공)"
		"EARLY_EIGHT":
			return "파울 (8번 일찍)"
	return "파울"


# ---------- 홀과 게임 끝 ----------

func _end_hole(winner: int) -> void:
	last_hole_winner = winner
	game_match.finish_hole(winner if player_count > 1 else 0)
	phase = "SCORECARD"
	if game_match.finished and player_count == 1:
		var total := game_match.solo_total_shots
		if best_solo == 0 or total < best_solo:
			best_solo = total
			SettingsStore.set_values("pocketball", {"best_solo": best_solo})
	_phase_tween = create_tween()
	_phase_tween.tween_interval(scorecard_seconds)
	_phase_tween.tween_callback(_after_scorecard)
	queue_redraw()
	monitor_changed.emit("")


func _after_scorecard() -> void:
	if game_match.finished:
		phase = "DONE"
	else:
		game_match.next_hole()
		phase = "PLAY"
		_new_rack()
		last_stop = Vector2.INF
	queue_redraw()
	monitor_changed.emit("%s" % ("게임이 끝났어요! R 로 다시 시작" if phase == "DONE" else "%d번째 홀! %s 부터 브레이크" % [game_match.hole, player_name(rules.current)]))


## 혼자 칠 때 8번 일찍 → 같은 홀을 다시 (타수는 이어서)
func _retry_hole() -> void:
	rules.start_hole(0, player_count, true)
	_new_rack()
	last_stop = Vector2.INF
	queue_redraw()


# ---------- 공 움직임 ----------

## 브레이크: 15개가 흩어지고, 들어간 공은 포켓으로. 8번이 들어갔으면 빈 자리에 다시 놓아요.
func _scatter_for(events: Array) -> void:
	var seed_value := forced_seed if forced_seed > 0 else _rng.randi()
	var numbers: Array = balls.keys()
	numbers.sort()
	var target := table.scatter_positions(seed_value, numbers)
	_scatter_from = balls.duplicate()
	var going: Array = []
	var respot := false
	for e in events:
		if e["type"] == "POCKET" and e["ball"] != 8:
			going.append(e["ball"])
		elif e["type"] == "RESPOT_EIGHT":
			respot = true
	balls = target.duplicate()
	for n in going:
		_ghosts[n] = balls[n]
		balls.erase(n)
		pocketed.append(n)
		_count_pocket(events, n)
	if respot:
		var others := balls.duplicate()
		others.erase(8)
		var table_rect := table.table_rect()
		balls[8] = table.free_spot(table_rect.get_center(), others)
	_save_balls()
	_scatter_t = 0.0
	var tween := create_tween()
	_tweens.append(tween)
	tween.tween_method(func(t: float): _scatter_t = t; queue_redraw(), 0.0, 1.0, SCATTER_SECONDS)
	tween.tween_callback(func():
		_scatter_from.clear()
		for n in going:
			if _ghosts.has(n):
				_start_sink(n, _ghosts[n])
		_ghosts.clear())


func _count_pocket(events: Array, ball: int) -> void:
	for e in events:
		if e["type"] == "POCKET" and e["ball"] == ball and e["player"] < pockets_by_player.size():
			pockets_by_player[e["player"]] += 1


## 맞힌 공을 당구대에서 빼고, 가장 가까운 포켓으로 굴려요
func _pocket(n: int, player: int) -> void:
	if not balls.has(n):
		return
	var from: Vector2 = balls[n]
	balls.erase(n)
	pocketed.append(n)
	if player < pockets_by_player.size():
		pockets_by_player[player] += 1
	_save_balls()
	_start_sink(n, from)


func _start_sink(n: int, from: Vector2) -> void:
	_sinking[n] = {"from": from, "to": table.nearest_pocket(from), "k": 0.0}
	var tween := create_tween()
	_tweens.append(tween)
	tween.tween_method(func(k: float):
		if _sinking.has(n):
			_sinking[n]["k"] = k
		queue_redraw(), 0.0, 1.0, SINK_SECONDS)
	tween.tween_callback(func():
		_sinking.erase(n)
		queue_redraw())
	queue_redraw()


## 8번 일찍: 그 공 위에 잠깐 X
func _show_x() -> void:
	_x_ball = 8
	var tween := create_tween()
	_tweens.append(tween)
	tween.tween_interval(X_SECONDS)
	tween.tween_callback(func():
		_x_ball = 0
		queue_redraw())


## 움직이던 연출을 바로 끝난 모습으로 (다음 공이 멈췄을 때)
func _snap_animations() -> void:
	_stop_animations()
	queue_redraw()


func _process(delta: float) -> void:
	if phase == "PLAY" and rules.broken and visible:
		_pulse += delta
		queue_redraw()


# ---------- 모니터 글자 ----------

## 모니터에 보여 줄 "남은 공 줄" (BBCode). 들어간 공은 흐리게.
func balls_bbcode() -> String:
	var parts: PackedStringArray = []
	for n in range(1, 16):
		var color := "#444444" if pocketed.has(n) else ("#ffffff" if n != 8 else "#ffd24a")
		parts.append("[color=%s]%d[/color]" % [color, n])
	return "[center]" + "  ".join(parts) + "[/center]"


## 모니터 아래쪽 칸: 홀 번호, 지금 차례, 사람마다 종류·넣은 공·점수. 스코어카드·끝 화면도 여기서.
func status_bbcode() -> String:
	if phase == "SCORECARD" or phase == "DONE":
		return _scorecard_bbcode()
	var m := game_match
	var lines: PackedStringArray = []
	lines.append("[center][font_size=34]홀 %d / %d[/font_size][/center]" % [m.hole, PoolMatch.HOLES])
	var turn := "[color=#%s]지금 %s 차례[/color]" % [(PLAYER_COLORS[rules.current] as Color).to_html(false), player_name(rules.current)]
	if player_count == 1:
		turn = "[color=#ffd24a]지금 %d번째 샷[/color]" % (rules.shots[0] + 1)
	if rules.free_ball:
		turn += "  ★프리볼 (아무 데나)" if rules.free_anywhere else "  ★프리볼"
	if not rules.broken:
		turn += "  (브레이크!)"
	lines.append("[center][font_size=48]%s[/font_size][/center]" % turn)
	for i in player_count:
		var color: String = PLAYER_COLORS[i].to_html(false)
		var group := String(GROUP_NAMES[rules.groups[i]])
		var extra := ""
		if rules.eliminated[i]:
			extra = " · 탈락"
		var count: int = pockets_by_player[i] if i < pockets_by_player.size() else 0
		var score_text := "점수 %d" % m.scores[i] if player_count > 1 else "타수 %d" % rules.shots[0]
		var line := "[color=#%s]%s[/color]  %s · 넣은 공 %d · %s%s" % [color, player_name(i), group, count, score_text, extra]
		if rules.eliminated[i]:
			line = "[color=#777777]%s  %s · 넣은 공 %d%s[/color]" % [player_name(i), group, count, extra]
		lines.append("[font_size=30]" + line + "[/font_size]")
	return "\n".join(lines)


func _scorecard_bbcode() -> String:
	var m := game_match
	var lines: PackedStringArray = []
	var cells: PackedStringArray = []
	for h in PoolMatch.HOLES:
		if h < m.hole_winners.size():
			var w: int = m.hole_winners[h]
			cells.append("[color=#ffd24a]%s[/color]" % (player_name(w) if player_count > 1 else "✓"))
		else:
			cells.append("[color=#555555]·[/color]")
	if phase == "DONE":
		if player_count == 1:
			lines.append("[center][font_size=48][color=#ffd24a]9홀 끝! 총 %d타[/color][/font_size][/center]" % m.solo_total_shots)
			lines.append("[center][font_size=34]최고 기록 %d타[/font_size][/center]" % best_solo)
		else:
			var names: PackedStringArray = []
			for w in m.winners():
				names.append(player_name(w))
			var title_text := "공동 우승 " if m.winners().size() > 1 else "우승 "
			lines.append("[center][font_size=52][color=#ffd24a]%s%s![/color][/font_size][/center]" % [title_text, " · ".join(names)])
	else:
		var who := "" if player_count == 1 else " · %s 승리" % player_name(last_hole_winner)
		lines.append("[center][font_size=44][color=#ffd24a]%d홀 끝%s[/color][/font_size][/center]" % [m.hole, who])
	lines.append("[center][font_size=34]%s[/font_size][/center]" % "  ".join(cells))
	if player_count > 1:
		var scores: PackedStringArray = []
		for i in player_count:
			scores.append("[color=#%s]%s %d점[/color]" % [PLAYER_COLORS[i].to_html(false), player_name(i), m.scores[i]])
		lines.append("[center][font_size=34]%s[/font_size][/center]" % "   ".join(scores))
	return "\n".join(lines)


## 가짜 볼트래커가 읽는 공 자리 파일 (판정에는 안 써요)
func _save_balls() -> void:
	if table == null:
		return
	var positions := {}
	for n in balls:
		positions[str(n)] = [snappedf(balls[n].x, 0.1), snappedf(balls[n].y, 0.1)]
	var area := table.rack_area()
	var rect := table.table_rect()
	var data := {
		"balls": positions, "broken": broken, "pocketed": pocketed,
		"mat": [table.mat_mm.x, table.mat_mm.y],
		"table": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
		"hit_distance": table.hit_distance(),
		"rack": {"center": [area["center"].x, area["center"].y], "radius": area["radius"]}}
	var file := FileAccess.open(SettingsStore.location().path_join(MOCK_FILE), FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data))
	file.close()


# ---------- 그리기 ----------

func _draw() -> void:
	if mapping == null:
		return
	if balls.is_empty():
		_new_rack()
	_draw_table()
	for n in balls:
		_draw_ball(n, _shown_pos(n, balls[n]))
	for n in _ghosts:
		_draw_ball(n, _shown_pos(n, _ghosts[n]))
	for n in _sinking:
		var sink: Dictionary = _sinking[n]
		var k: float = sink["k"]
		var eased := 1.0 - (1.0 - k) * (1.0 - k)
		_draw_ball(n, sink["from"].lerp(sink["to"], eased), 1.0 - 0.7 * k, 1.0 - k)
	_draw_hints()
	if last_stop != Vector2.INF:
		_draw_polygon_mm(_circle_mm(last_stop, 16.0), Color.WHITE)


## 지금 사람이 노릴 수 있는 공 둘레의 숨 쉬는 흰 고리, 8번 일찍 X, 프리볼 별
func _draw_hints() -> void:
	if phase == "PLAY" and rules.broken and _scatter_from.is_empty():
		var breath := 0.5 + 0.5 * sin(_pulse * 4.0)
		for n in rules.playable_balls():
			if balls.has(n):
				var ring := _circle_mm(balls[n], table.ball_radius * (1.2 + 0.12 * breath))
				var line := PackedVector2Array()
				for p in ring:
					line.append(_px(p))
				line.append(line[0])
				draw_polyline(line, Color(1, 1, 1, 0.45 + 0.55 * breath), 7.0)
	if _x_ball > 0 and balls.has(_x_ball):
		var c: Vector2 = balls[_x_ball]
		var d := table.ball_radius * 0.8
		draw_line(_px(c + Vector2(-d, -d)), _px(c + Vector2(d, d)), LINE_COLOR, 14.0)
		draw_line(_px(c + Vector2(-d, d)), _px(c + Vector2(d, -d)), LINE_COLOR, 14.0)
	if phase == "PLAY" and rules.free_ball and mapping != null:
		if rules.free_anywhere:
			# "어디서든 OK": 당구대 위에 작은 별을 여러 개
			var rect := table.table_rect()
			for fx in [0.2, 0.5, 0.8]:
				for fy in [0.3, 0.7]:
					_draw_star(rect.position + Vector2(rect.size.x * fx, rect.size.y * fy), 70.0)
		else:
			var start := mapping.start_circle()
			_draw_star(Vector2(start.x, start.y - start.z - 170.0), 100.0)


func _draw_star(center: Vector2, outer: float) -> void:
	var star := PackedVector2Array()
	for i in 11:
		var radius := outer if i % 2 == 0 else outer * 0.42
		var a := -PI / 2.0 + TAU * i / 10.0
		star.append(_px(center + Vector2(cos(a), sin(a)) * radius))
	draw_polyline(star, LINE_COLOR, 8.0)


## 흩어지는 동안에는 처음 자리에서 새 자리로 움직이는 중간 자리
func _shown_pos(n: int, target: Vector2) -> Vector2:
	if _scatter_from.has(n):
		var eased := 1.0 - (1.0 - _scatter_t) * (1.0 - _scatter_t)
		return _scatter_from[n].lerp(target, eased)
	return target


func _px(mm: Vector2) -> Vector2:
	return mapping.mm_to_pixel(mm)


func _draw_table() -> void:
	var t := table.table_rect()
	var corners := PackedVector2Array([
		_px(t.position), _px(Vector2(t.end.x, t.position.y)), _px(t.end), _px(Vector2(t.position.x, t.end.y))])
	draw_colored_polygon(corners, FELT_COLOR)
	var outline := corners.duplicate()
	outline.append(corners[0])
	draw_polyline(outline, LINE_COLOR, 6.0)
	for pocket in table.pockets():
		var ring := _circle_mm(pocket, PoolTable.POCKET_DIAMETER / 2.0)
		_draw_polygon_mm(ring, Color(0, 0, 0))
		var line := PackedVector2Array()
		for p in ring:
			line.append(_px(p))
		line.append(line[0])
		draw_polyline(line, LINE_COLOR, 5.0)


func _draw_ball(n: int, center: Vector2, grow := 1.0, alpha := 1.0) -> void:
	var r := table.ball_radius * grow
	var base: Color = BALL_COLORS[n if n <= 8 else n - 8]
	# 흰 테두리 (8번은 두껍게), 그 안에 공 색
	var rim := r * (0.16 if n == 8 else 0.08)
	_draw_polygon_mm(_circle_mm(center, r), _fade(LINE_COLOR, alpha))
	_draw_polygon_mm(_circle_mm(center, r - rim), _fade(base, alpha))
	if n > 8:
		_draw_stripe(center, r - rim, alpha)
		_draw_polygon_mm(_circle_mm(center, r * 0.5), _fade(base, alpha))
	# 가운데 큰 흰 숫자
	var size := mapping.mm_size_to_pixel(center, Vector2(r, r))
	var font := ThemeDB.fallback_font
	var font_size := int(maxf(12.0, size.y * 0.9))
	var text := str(n)
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var at := _px(center) + Vector2(-text_size.x / 2.0, font.get_ascent(font_size) - text_size.y / 2.0)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _fade(LINE_COLOR, alpha))


## 줄무늬 공의 가운데 흰 띠
func _draw_stripe(center: Vector2, r: float, alpha := 1.0) -> void:
	var half := asin(0.5)
	var band := PackedVector2Array()
	for i in range(0, 11):
		var a := -half + 2.0 * half * i / 10.0
		band.append(center + Vector2(cos(a), sin(a)) * r)
	for i in range(0, 11):
		var a := PI - half + 2.0 * half * i / 10.0
		band.append(center + Vector2(cos(a), sin(a)) * r)
	_draw_polygon_mm(band, _fade(LINE_COLOR, alpha))


func _circle_mm(center: Vector2, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in CIRCLE_POINTS:
		var a := TAU * i / CIRCLE_POINTS
		points.append(center + Vector2(cos(a), sin(a)) * r)
	return points


func _draw_polygon_mm(points_mm: PackedVector2Array, color: Color) -> void:
	var points := PackedVector2Array()
	for p in points_mm:
		points.append(_px(p))
	draw_colored_polygon(points, color)


static func _fade(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * alpha)

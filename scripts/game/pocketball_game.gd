class_name PocketballGame
extends MatGame
## 포켓볼 퍼팅: 매트에 당구대와 세모 랙 15개를 그리고, 공이 멈춘 자리가 어느 당구공인지 판정해요.
## 단계 3: 8볼 규칙(종류·차례·파울·8번·9홀 점수)을 EightBallRules / PoolMatch 로 붙였어요.
## 이 파일은 "그리기 + 규칙 결과를 글자와 움직임으로 바꾸기" 를 맡아요.

## 모니터에 알릴 일이 생겼어요. text 가 비어 있지 않으면 결과 글자로 보여 줘요.
signal monitor_changed(text: String)
## 모니터 연출을 해 달라고 알려요 (MonitorFx 가 줄 세워서 보여 줘요)
signal effect(kind: String, data: Dictionary)
## 소리를 내 달라고 알려요. 소리는 단계 7 에서 연결해요 (지금은 아무도 안 들어요).
signal sfx_requested(sfx_name: String)
## 캐릭터 멘트를 해 달라고 알려요 (when: break group_solid group_stripe pocket combo foul free_ball miss eight_ready early8 hole_win run_out champion turn)
signal voice_requested(when: String, player: int)

## 진짜 당구공 색 (1~7, 8). 9~15 는 1~7 과 같은 색 + 흰 띠.
const BALL_COLORS := BallArt.COLORS
const FELT_COLOR := Color(0.03, 0.27, 0.12)
const LINE_COLOR := Color.WHITE
const CIRCLE_POINTS := 40
const SCATTER_SECONDS := 1.0
const SINK_SECONDS := 0.6
const X_SECONDS := 1.5
## 랙 놓기 연출 (볼링 핀 등장처럼): 공이 위에서 하나씩 떨어져 "딱" 놓여요
const RACK_GAP := 0.12
const RACK_FALL := 0.32
const RACK_DROP_MM := 420.0
## 숫자 칸 (흰 동그라미) 크기: 공 반지름의 이만큼
const NUMBER_DISC := 0.52
const NUMBER_COLOR := Color(0.07, 0.07, 0.1)
## 가짜 볼트래커(tools/mock_golf_tracker.py)가 읽는 공 자리 파일 이름
const MOCK_FILE := "mock_balls.json"
const GROUP_NAMES := {"NONE": "아직", "SOLID": "색깔공", "STRIPE": "띠공"}

var table := PoolTable.new()
## 지금 당구대 위 공들 (번호 -> mm 자리). 이미 들어간 공은 없어요. 판정은 이걸로 해요.
var balls: Dictionary = {}
## 이번 홀에서 들어간 공 번호들
var pocketed: Array[int] = []
## 한 게임 (9홀, 점수, 홀 규칙)
var game_match := PoolMatch.new(2)
## 사람 수 (1~4)
var player_count := 2
## 사람마다 고른 바다 친구 id (처음 메뉴에서 골라요). 비어 있으면 P1, P2 … 로 불러요.
var friends: Array[String] = []
## "PLAY" 치는 중 / "SCORECARD" 홀 끝 스코어카드 / "DONE" 9홀 끝
var phase := "PLAY"
## 스코어카드를 보여 주는 시간 (초). 시험에서는 짧게 해요.
var scorecard_seconds := 8.0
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
## 사람마다 넣은 공 번호들 (모니터 카드에 작은 공 그림으로)
var pocketed_by_player: Array = []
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
## 랙 놓기 연출: 시간(초, -1 이면 안 하는 중), 놓이는 순서, 놓인 공 수, 끝나면 GAME START 를 알릴지
var _intro_t := -1.0
var _intro_order: Array = []
var _intro_landed := 0
var _intro_announce := false
## 방금 친 사람 (규칙이 차례를 넘기기 전에 기억해 둬요)
var _shooter := 0
## 매트 연출 목록 (흰 물결, 번쩍, X, 반짝, 테두리 깜빡). t 가 0보다 작으면 아직 시작 전 (기다리는 중)
var _fx: Array[Dictionary] = []


func _init() -> void:
	_rng.randomize()


func _ready() -> void:
	settings.load_saved()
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
	effect.emit("CLEAR", {})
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


## 소리 자리 (단계 7 에서 ElevenLabs 효과음을 연결해요): "break" "pocket" "foul" "miss" "win" "group"
func play_sfx(sfx_name: String) -> void:
	sfx_requested.emit(sfx_name)


## 처음 메뉴에서 인원과 바다 친구를 골랐어요 → 그 사람들로 처음부터 시작 (ids 는 치는 순서대로)
func start_game(ids: Array) -> void:
	friends.clear()
	for id in ids:
		if SeaFriends.IDS.has(id) and not friends.has(id):
			friends.append(id)
	player_count = clampi(friends.size() if friends.size() > 0 else player_count, 1, 4)
	reset()
	play_sfx("start")
	_play_rack_intro(true)
	monitor_changed.emit("%s 부터 브레이크! 공을 쳐 주세요" % name_of(0))


func _new_rack() -> void:
	_stop_animations()
	_mat_seen = mapping.mat_mm if mapping != null else PoolTable.REF_MAT
	table = PoolTable.new(_mat_seen, settings.radius(), mapping.start_circle() if mapping != null else Vector3.ZERO)
	balls = table.rack_positions()
	pocketed.clear()
	_fx.clear()
	pockets_by_player.clear()
	pocketed_by_player.clear()
	for i in player_count:
		pockets_by_player.append(0)
		pocketed_by_player.append([])
	_x_ball = 0
	_save_balls()


## 랙 공 15개가 하나씩 떨어져 놓이는 연출을 시작해요 (앞쪽 꼭짓점 공부터). announce 면 끝에 "GAME START!" 를 알려요.
func _play_rack_intro(announce: bool) -> void:
	_intro_order = balls.keys()
	_intro_order.sort_custom(func(a, b):
		var pa: Vector2 = balls[a]
		var pb: Vector2 = balls[b]
		return pa.x < pb.x or (is_equal_approx(pa.x, pb.x) and pa.y < pb.y))
	_intro_t = 0.0
	_intro_landed = 0
	_intro_announce = announce
	queue_redraw()


func is_intro_running() -> bool:
	return _intro_t >= 0.0


## 연출을 바로 끝내요 (공이 멈췄을 때). 놓이는 소리는 건너뛰고 GAME START 만 알려요.
func _finish_intro(announce_now := true) -> void:
	if _intro_t < 0.0:
		return
	_intro_t = -1.0
	if _intro_announce and announce_now:
		effect.emit("START", {"player": rules.current})
		voice_requested.emit("first", rules.current)
	_intro_announce = false
	queue_redraw()


## 공 n 의 놓이는 모습: {show, drop, grow, alpha}
func _intro_look(n: int) -> Dictionary:
	if _intro_t < 0.0:
		return {"show": true, "drop": 0.0, "grow": 1.0, "alpha": 1.0}
	var index := _intro_order.find(n)
	var k := clampf((_intro_t - index * RACK_GAP) / RACK_FALL, 0.0, 1.0)
	if _intro_t - index * RACK_GAP < 0.0:
		return {"show": false}
	var e := 1.0 - k
	return {"show": true, "drop": e * e * RACK_DROP_MM, "grow": 1.0 + 0.5 * e, "alpha": clampf(k * 3.0, 0.0, 1.0)}


func _stop_animations() -> void:
	_finish_intro(false)
	for tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	_scatter_from.clear()
	_scatter_t = 1.0
	_ghosts.clear()
	_sinking.clear()


## 사람 p 의 이름: 고른 바다 친구 이름 (펭귄, 물개 …). 아직 안 골랐으면 P1, P2 …
func name_of(p: int) -> String:
	if p >= 0 and p < friends.size():
		return SeaFriends.NAMES[friends[p]]
	return "P%d" % (p + 1)


## 사람 p 의 그림 BBCode (모니터 글자 안에 넣어요). 친구를 안 골랐으면 빈 글자.
func face_bbcode(p: int, size: int, pose := "idle") -> String:
	if p >= 0 and p < friends.size():
		return "[img=%d]%s[/img]" % [size, SeaFriends.face_path(friends[p], pose)]
	return ""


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
	_shooter = rules.current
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
	_shooter = rules.current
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
					lines.append("8번! %s 홀 승리" % name_of(p) if player_count > 1 else "8번! 홀 끝")
					hit = true
				elif not broke:
					lines.append("%d번 들어감!" % e["ball"] + ("" if streak_stop else " 계속"))
					hit = true
			"GROUP_SET":
				lines.append("%s %s!" % [name_of(p), GROUP_NAMES[e["group_set"]]] if player_count > 1
					else "%s 으로 정해졌어요!" % GROUP_NAMES[e["group_set"]])
			"FOUL":
				lines.append(_foul_text(e["kind"]))
			"FREE_BALL":
				lines.append("→ %s 프리볼" % name_of(p) + (" (어디서든 OK)" if rules.free_anywhere else ""))
			"STREAK_LIMIT":
				lines.append("연속 %d번! 다음 사람" % e["count"])
			"FREE_RETRY":
				lines.append("프리볼! 한 번 더 쳐요")
			"MISS":
				lines.append("미스 (아무 공도 안 맞음)")
			"TURN":
				if not (e["player"] == rules.current and lines.size() > 0 and lines[-1].begins_with("→")):
					lines.append("→ %s 차례" % name_of(e["player"]))
			"ELIMINATED":
				if e["reason"] == "EARLY_EIGHT":
					_show_x()
					lines.append("8번 일찍… %s 탈락" % name_of(p))
				else:
					lines.append("앗, 브레이크에 8번이! %s 탈락" % name_of(p))
			"HOLE_WIN":
				winner = p
				if lines.is_empty() or not lines[-1].begins_with("8번!"):
					lines.append("%s만 남았어요! 홀 승리" % name_of(p))
			"HOLE_FAIL":
				failed = true
				_show_x()
				lines.append("8번 일찍… 다시 해 보세요")
	_save_balls()
	_emit_effects(events, broke)
	monitor_changed.emit("")
	if winner >= 0:
		_end_hole(winner)
	elif failed:
		_retry_hole()
	return {"text": "\n".join(lines), "hit": hit}


## 규칙 이벤트 -> 모니터 연출(줄 세우기) + 매트 연출 + 소리 자리
func _emit_effects(events: Array, broke: bool) -> void:
	var win_kind := ""
	var eight_in := false
	var free_next := -1
	for e in events:
		if e["type"] == "RUN_OUT":
			win_kind = "RUN_OUT"
		elif e["type"] == "BREAK_AND_RUN":
			win_kind = "BREAK_RUN"
		elif e["type"] == "POCKET" and e["ball"] == 8:
			eight_in = true
		elif e["type"] == "FREE_BALL":
			free_next = e["player"]
	var pocket_voiced := false
	var miss_player := -1
	var voiced_other := false
	if broke:
		play_sfx("break")
		voice_requested.emit("break", _shooter)
		pocket_voiced = true  # 브레이크 때는 "들어갔다" 멘트를 따로 안 해요
	for e in events:
		var p: int = e.get("player", 0)
		match e["type"]:
			"GROUP_SET":
				effect.emit("GROUP", {"player": p, "group": e["group_set"]})
				_add_fx("sparkle", Vector2.ZERO, 1.0, 0.0, {"group": e["group_set"]})
				play_sfx("group")
				voice_requested.emit("group_stripe" if e["group_set"] == "STRIPE" else "group_solid", p)
				voiced_other = true
			"POCKET":
				if e["ball"] != 8:
					var streak: int = e.get("streak", 0)
					effect.emit("POCKET", {"player": p, "ball": e["ball"], "streak": streak, "broke": broke})
					play_sfx("pocket")
					if not pocket_voiced and not voiced_other:
						pocket_voiced = true
						voice_requested.emit("combo" if streak >= 2 else "pocket", p)
					if rules.can_hit_eight(p) and winner_of(events) < 0 and not rules.eliminated[p]:
						voice_requested.emit("eight_ready", p)
						voiced_other = true
			"FOUL":
				if last_stop != Vector2.INF:
					_add_fx("xmark", last_stop, 0.8)
				play_sfx("foul")
				if e["kind"] != "EARLY_EIGHT":  # 8번 일찍은 아래 ELIMINATED 에서 따로 보여 줘요
					effect.emit("FOUL", {"player": p, "kind": e["kind"], "next": free_next})
					voice_requested.emit("foul", p)
					voiced_other = true
					if free_next >= 0:
						voice_requested.emit("free_ball", free_next)
			"MISS":
				_add_fx("wobble", last_stop, 0.6)
				play_sfx("miss")
				effect.emit("MISS", {"player": p})
				voice_requested.emit("miss", p)
				miss_player = p
			"ELIMINATED":
				effect.emit("EARLY8", {"player": p, "break": e.get("reason", "") == "BREAK_EIGHT"})
				voice_requested.emit("early8", p)
			"TURN":
				if miss_player >= 0 and e["player"] != miss_player and winner_of(events) < 0:
					voice_requested.emit("turn", e["player"])
			"HOLE_WIN":
				var kind := win_kind if win_kind != "" else ("EIGHT_BALL" if eight_in else "LAST")
				effect.emit(kind, {"player": p})
				if kind == "RUN_OUT" or kind == "BREAK_RUN":
					play_sfx("runout")
					voice_requested.emit("run_out", p)
				else:
					play_sfx("win")
					voice_requested.emit("hole_win", p)
				if eight_in:
					_add_fx("border", Vector2.ZERO, 1.5, 0.5)


## 이 결과에 홀 승리가 들어 있으면 이긴 사람, 아니면 -1
func winner_of(events: Array) -> int:
	for e in events:
		if e["type"] == "HOLE_WIN":
			return e["player"]
	return -1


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
	effect.emit("SCORECARD", {"winner": winner})
	_phase_tween = create_tween()
	_phase_tween.tween_interval(scorecard_seconds)
	_phase_tween.tween_callback(_after_scorecard)
	queue_redraw()
	monitor_changed.emit("")


func _after_scorecard() -> void:
	if game_match.finished:
		phase = "DONE"
		var winners: Array = game_match.winners()
		effect.emit("CHAMPION", {"winners": winners})
		play_sfx("champion")
		if not winners.is_empty():
			voice_requested.emit("champion", winners[0])
	else:
		effect.emit("NEXT_HOLE", {})
		game_match.next_hole()
		phase = "PLAY"
		_new_rack()
		last_stop = Vector2.INF
		play_sfx("hole_next")
		voice_requested.emit("hole_%d" % game_match.hole, -1)
		_play_rack_intro(false)
	queue_redraw()
	monitor_changed.emit("%s" % ("게임이 끝났어요! R 로 다시 시작" if phase == "DONE" else "%d번째 홀! %s 부터 브레이크" % [game_match.hole, name_of(rules.current)]))


## 홀 스코어카드 표 데이터 (하네스 ResultCards.show_card 모양)
func scorecard_data() -> Dictionary:
	var solo := player_count == 1
	var players: Array = []
	for i in player_count:
		var cells: Array = []
		var wins: Array = []
		for h in game_match.hole_winners.size():
			var won: bool = solo or game_match.hole_winners[h] == i
			cells.append("1" if won else "0")
			if won:
				wins.append(h)
		players.append({"name": name_of(i), "color": PoolTheme.PLAYER_COLORS[i], "face": friends[i] if i < friends.size() else "penguin",
			"cells": cells, "wins": wins, "winner": (not solo) and i == last_hole_winner,
			"score": ("%d타" % rules.shots[0]) if solo else str(game_match.scores[i])})
	var title := "%d번 홀 끝" % game_match.hole if solo else "%d번 홀 결과" % game_match.hole
	return {"title": title, "holes": PoolMatch.HOLES, "score_title": "타수" if solo else "점수", "players": players}


## 9홀이 끝난 우승 화면 표 데이터 (하네스 ResultCards.show_champion 모양)
func champion_data() -> Dictionary:
	var winners: Array = []
	for w in game_match.winners():
		winners.append({"name": name_of(w), "color": PoolTheme.PLAYER_COLORS[w], "face": friends[w] if w < friends.size() else "penguin"})
	if winners.is_empty():
		winners.append({"name": name_of(0), "color": PoolTheme.PLAYER_COLORS[0], "face": friends[0] if not friends.is_empty() else "penguin"})
	var lines: Array = []
	if player_count == 1:
		lines.append("총 %d타 · 최고 기록 %d타" % [game_match.solo_total_shots, best_solo])
	else:
		for i in player_count:
			lines.append("%s %d점" % [name_of(i), game_match.scores[i]])
	return {"subtitle": "9홀 끝", "title": "9홀 끝!" if player_count == 1 else "", "winners": winners, "lines": lines, "footer": ""}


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
	_add_fx("wave", table.rack_area()["center"], SCATTER_SECONDS)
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
		_add_fx("flash", table.nearest_pocket(balls[n]), 0.5, SCATTER_SECONDS + SINK_SECONDS - 0.1)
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
				_start_sink(n, _ghosts[n], false)
		_ghosts.clear())


func _count_pocket(events: Array, ball: int) -> void:
	for e in events:
		if e["type"] == "POCKET" and e["ball"] == ball and e["player"] < pockets_by_player.size():
			pockets_by_player[e["player"]] += 1
			pocketed_by_player[e["player"]].append(ball)


## 맞힌 공을 당구대에서 빼고, 가장 가까운 포켓으로 굴려요
func _pocket(n: int, player: int) -> void:
	if not balls.has(n):
		return
	var from: Vector2 = balls[n]
	balls.erase(n)
	pocketed.append(n)
	if player < pockets_by_player.size():
		pockets_by_player[player] += 1
		pocketed_by_player[player].append(n)
	_save_balls()
	_start_sink(n, from)


func _start_sink(n: int, from: Vector2, flash := true) -> void:
	_sinking[n] = {"from": from, "to": table.nearest_pocket(from), "k": 0.0}
	if flash:
		_add_fx("flash", table.nearest_pocket(from), 0.5, SINK_SECONDS - 0.1)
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
	_finish_intro(true)  # 랙이 놓이는 도중에 공이 멈추면 바로 끝내요
	_stop_animations()
	queue_redraw()


func _process(delta: float) -> void:
	var dirty := false
	if _intro_t >= 0.0:
		_intro_t += delta
		while _intro_landed < _intro_order.size() and _intro_t >= _intro_landed * RACK_GAP + RACK_FALL:
			_intro_landed += 1
			play_sfx("rack")  # 공이 놓일 때마다 "딱"
		if _intro_landed >= _intro_order.size():
			_finish_intro()
		dirty = true
	if phase == "PLAY" and rules.broken and visible:
		_pulse += delta
		dirty = true
	if not _fx.is_empty():
		for f in _fx:
			f["t"] += delta
		_fx = _fx.filter(func(f): return f["t"] < f["dur"])
		dirty = true
	if dirty:
		queue_redraw()


## 매트 연출 하나를 더해요. delay 초 뒤에 시작해요.
func _add_fx(kind: String, pos: Vector2, dur: float, delay := 0.0, data: Dictionary = {}) -> void:
	_fx.append({"kind": kind, "pos": pos, "t": -delay, "dur": dur, "data": data})
	queue_redraw()


# ---------- 모니터 글자 ----------

## 모니터에 보여 줄 "남은 공 줄" (BBCode). 들어간 공은 흐리게.
func balls_bbcode() -> String:
	var parts: PackedStringArray = []
	for n in range(1, 16):
		var color := "#444444" if pocketed.has(n) else ("#ffffff" if n != 8 else "#ffd24a")
		parts.append("[color=%s]%d[/color]" % [color, n])
	return "[center]" + "  ".join(parts) + "[/center]"


## 모니터 아래쪽 칸: 홀 번호, 지금 차례(캐릭터 크게), 사람마다 캐릭터·종류·넣은 공·점수. 스코어카드·끝 화면도 여기서.
func status_bbcode() -> String:
	if phase == "SCORECARD" or phase == "DONE":
		return _scorecard_bbcode()
	var m := game_match
	var lines: PackedStringArray = []
	lines.append("[center][font_size=30]홀 %d / %d[/font_size][/center]" % [m.hole, PoolMatch.HOLES])
	var cur := rules.current
	var turn := "%s [font_size=46][color=#ffd24a]%s 차례[/color][/font_size]" % [face_bbcode(cur, 84, "happy" if rules.broken else "idle"), name_of(cur)]
	if player_count == 1:
		turn = "%s [font_size=46][color=#ffd24a]%s · %d번째 샷[/color][/font_size]" % [face_bbcode(cur, 84), name_of(cur), rules.shots[0] + 1]
	if rules.free_ball:
		turn += "  [font_size=36]★프리볼 (아무 데나)[/font_size]" if rules.free_anywhere else "  [font_size=36]★프리볼[/font_size]"
	if not rules.broken:
		turn += "  [font_size=36](브레이크!)[/font_size]"
	lines.append("[center]%s[/center]" % turn)
	for i in player_count:
		var group := String(GROUP_NAMES[rules.groups[i]])
		var count: int = pockets_by_player[i] if i < pockets_by_player.size() else 0
		var score_text := "점수 %d" % m.scores[i] if player_count > 1 else "타수 %d" % rules.shots[0]
		var line := "%s %s  %s · 넣은 공 %d · %s" % [face_bbcode(i, 40, "head" if rules.eliminated[i] else "idle"), name_of(i), group, count, score_text]
		if rules.eliminated[i]:
			line = "[color=#777777]%s %s  %s · 넣은 공 %d · 탈락[/color]" % [face_bbcode(i, 40, "head"), name_of(i), group, count]
		lines.append("[font_size=28]" + line + "[/font_size]")
	return "\n".join(lines)


func _scorecard_bbcode() -> String:
	var m := game_match
	var lines: PackedStringArray = []
	var cells: PackedStringArray = []
	for h in PoolMatch.HOLES:
		if h < m.hole_winners.size():
			var w: int = m.hole_winners[h]
			cells.append(face_bbcode(w, 40, "happy") if player_count > 1 and face_bbcode(w, 40) != "" else "[color=#ffd24a]%s[/color]" % (name_of(w) if player_count > 1 else "✓"))
		else:
			cells.append("[color=#555555]·[/color]")
	if phase == "DONE":
		if player_count == 1:
			lines.append("[center]%s [font_size=44][color=#ffd24a]%s 9홀 끝! 총 %d타[/color][/font_size][/center]" % [face_bbcode(0, 90, "trophy"), name_of(0), m.solo_total_shots])
			lines.append("[center][font_size=32]최고 기록 %d타[/font_size][/center]" % best_solo)
		else:
			var names: PackedStringArray = []
			var faces := ""
			for w in m.winners():
				names.append(name_of(w))
				faces += face_bbcode(w, 90, "trophy")
			var title_text := "공동 우승 " if m.winners().size() > 1 else "우승 "
			lines.append("[center]%s[/center]" % faces)
			lines.append("[center][font_size=48][color=#ffd24a]%s%s![/color][/font_size][/center]" % [title_text, " · ".join(names)])
	else:
		var who := "" if player_count == 1 else " · %s 승리" % name_of(last_hole_winner)
		var face := face_bbcode(last_hole_winner, 70, "happy") if player_count > 1 else ""
		lines.append("[center]%s [font_size=42][color=#ffd24a]%d홀 끝%s[/color][/font_size][/center]" % [face, m.hole, who])
	lines.append("[center][font_size=32]%s[/font_size][/center]" % "  ".join(cells))
	if player_count > 1:
		var scores: PackedStringArray = []
		for i in player_count:
			scores.append("%s %s %d점" % [face_bbcode(i, 34), name_of(i), m.scores[i]])
		lines.append("[center][font_size=30]%s[/font_size][/center]" % "   ".join(scores))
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
		var look := _intro_look(n)
		if not look["show"]:
			continue
		_draw_ball(n, _shown_pos(n, balls[n]) - Vector2(0, look["drop"]), look["grow"], look["alpha"])
	for n in _ghosts:
		_draw_ball(n, _shown_pos(n, _ghosts[n]))
	for n in _sinking:
		var sink: Dictionary = _sinking[n]
		var k: float = sink["k"]
		var eased := 1.0 - (1.0 - k) * (1.0 - k)
		_draw_ball(n, sink["from"].lerp(sink["to"], eased), 1.0 - 0.7 * k, 1.0 - k)
	_draw_hints()
	_draw_fx()
	if last_stop != Vector2.INF:
		_draw_polygon_mm(_circle_mm(last_stop + _wobble_offset(), 16.0), Color.WHITE)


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


## 미스: 멈춘 자리 흰 점이 살짝 흔들려요
func _wobble_offset() -> Vector2:
	for f in _fx:
		if f["kind"] == "wobble" and f["t"] >= 0.0:
			var k: float = f["t"] / f["dur"]
			return Vector2(sin(f["t"] * 45.0) * 30.0 * (1.0 - k), 0.0)
	return Vector2.ZERO


func _ring_px(center_mm: Vector2, r_mm: float, color: Color, width: float) -> void:
	var points := _circle_mm(center_mm, r_mm)
	var line := PackedVector2Array()
	for p in points:
		line.append(_px(p))
	line.append(line[0])
	draw_polyline(line, color, width)


## 매트 연출: 흰 물결(브레이크), 포켓 번쩍, 파울 X, 종류 반짝, 승리 테두리 깜빡 (모두 흰색, 글자 없음)
func _draw_fx() -> void:
	for f in _fx:
		if f["t"] < 0.0:
			continue
		var k: float = f["t"] / f["dur"]
		var fade := 1.0 - k
		match f["kind"]:
			"wave":
				_ring_px(f["pos"], lerpf(120.0, 1800.0, k), Color(1, 1, 1, 0.85 * fade), 10.0)
				_ring_px(f["pos"], lerpf(60.0, 1400.0, k), Color(1, 1, 1, 0.5 * fade), 6.0)
			"flash":
				var r := lerpf(PoolTable.POCKET_DIAMETER * 0.6, PoolTable.POCKET_DIAMETER * 1.6, k)
				_ring_px(f["pos"], r, Color(1, 1, 1, fade), 14.0)
			"xmark":
				var c: Vector2 = f["pos"]
				var d := 110.0
				var xa := minf(1.0, (1.0 - k) * 5.0)
				draw_line(_px(c + Vector2(-d, -d)), _px(c + Vector2(d, d)), Color(1, 1, 1, xa), 14.0)
				draw_line(_px(c + Vector2(-d, d)), _px(c + Vector2(d, -d)), Color(1, 1, 1, xa), 14.0)
			"sparkle":
				var group := String(f["data"].get("group", ""))
				var blink := absf(sin(k * PI * 3.0)) * fade
				for n in balls:
					if EightBallRules.group_of(n) == group:
						_ring_px(balls[n], table.ball_radius * (1.25 + 0.25 * blink), Color(1, 1, 1, 0.3 + 0.7 * blink), 9.0)
			"border":
				var blink := (sin(k * TAU * 3.0 - PI / 2.0) + 1.0) / 2.0
				var t := table.table_rect()
				var corners := PackedVector2Array([_px(t.position), _px(Vector2(t.end.x, t.position.y)), _px(t.end),
					_px(Vector2(t.position.x, t.end.y)), _px(t.position)])
				draw_polyline(corners, Color(1, 1, 1, blink), 22.0)
				for pocket in table.pockets():
					_ring_px(pocket, PoolTable.POCKET_DIAMETER * 0.9, Color(1, 1, 1, blink), 12.0)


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
	var px_per_mm := mapping.mm_size_to_pixel(center, Vector2(1000, 1000)).y / 1000.0
	BallArt.draw(self, n, center, r, alpha, _px, px_per_mm)


## 공 번호 글자 크기 (BallArt 로 옮겼어요. 시험은 이 이름을 그대로 써요)
static func number_layout(n: int, ball_radius_mm: float, px_per_mm: float) -> Dictionary:
	return BallArt.number_layout(n, ball_radius_mm, px_per_mm)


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

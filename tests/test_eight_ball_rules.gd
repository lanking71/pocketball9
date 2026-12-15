extends SceneTree
## 8볼 규칙 시험 (그림 없이 계산만, 빠르게). 무작위는 고정해서 해요.
## 실행: godot --headless -s res://tests/test_eight_ball_rules.gd

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  실패: ", label)


func _initialize() -> void:
	_run.call_deferred()


func types(events: Array) -> Array:
	return events.map(func(e): return e["type"])


func has_event(events: Array, type: String) -> bool:
	return types(events).has(type)


## 브레이크를 끝낸 상태 (아무것도 안 들어가고 차례만 넘어간 상태로 만들지 않게, 들어간 공을 정할 수 있어요)
func broken_rules(count: int, pocketed: Array = [2]) -> EightBallRules:
	var r := EightBallRules.new(count)
	r.break_shot(true, pocketed)
	return r


func _run() -> void:
	# 브레이크: 2번(단색)·11번(띠) 순서로 → 브레이크한 사람 SOLID, 계속
	var r := EightBallRules.new(2)
	var ev := r.break_shot(true, [2, 11])
	check(r.groups[0] == "SOLID" and r.groups[1] == "NONE", "브레이크 첫 공 종류가 내 종류")
	check(r.current == 0 and not r.on_table.has(2) and not r.on_table.has(11), "계속 치고 공은 빠져요")
	check(types(ev) == ["POCKET", "POCKET", "GROUP_SET"], "브레이크 이벤트: " + str(types(ev)))

	# 브레이크에 아무것도 → 다음 사람, 둘 다 종류 없음
	r = EightBallRules.new(2)
	r.break_shot(true, [])
	check(r.current == 1 and r.groups == ["NONE", "NONE"] and not r.free_ball, "안 들어가면 다음 사람 (프리볼 없음)")
	# 일리걸 브레이크는 들어간 공이 있어도 무효
	r = EightBallRules.new(2)
	r.break_shot(false, [3])
	check(r.current == 1 and r.on_table.size() == 15, "일리걸 브레이크: 아무것도 안 들어감")

	# 브레이크에 8번 → 탈락, 8번 남음, 2명이면 상대 홀 승리
	r = EightBallRules.new(2)
	ev = r.break_shot(true, [8])
	check(r.eliminated[0] and r.winner == 1 and r.on_table.has(8), "브레이크 8번: 탈락, 상대 승리, 8번 남음")
	check(has_event(ev, "RESPOT_EIGHT") and has_event(ev, "HOLE_WIN"), "8번 다시 놓기 이벤트")
	# 3명이면 계속
	r = EightBallRules.new(3)
	r.break_shot(true, [8])
	check(r.eliminated[0] and r.winner == -1 and r.current == 1, "3명: 한 명 탈락하고 계속")

	# 종류 없는 사람이 12번 → STRIPE, 계속
	r = EightBallRules.new(2)
	r.break_shot(true, [])
	ev = r.shot(12)
	check(r.groups[1] == "STRIPE" and r.current == 1 and not r.on_table.has(12), "종류 없는 사람이 12번 → STRIPE, 계속")
	check(has_event(ev, "GROUP_SET"), "GROUP_SET 이벤트")

	# 내 종류 공 → 계속 / 다른 종류 → 파울 + 프리볼
	r = broken_rules(2, [2])
	r.shot(3)
	check(r.current == 0 and r.on_table.size() == 13, "내 종류 → 계속")
	ev = r.shot(10)
	check(r.current == 1 and r.free_ball and r.on_table.has(10), "다른 종류 → 파울, 공 그대로, 다음 사람 프리볼")
	check(has_event(ev, "FOUL") and has_event(ev, "FREE_BALL"), "FOUL·FREE_BALL 이벤트")
	# 프리볼 사람이 미스 → 한 번 더, 또 미스 → 차례 넘김
	ev = r.shot(0)
	check(r.current == 1 and not r.free_ball and has_event(ev, "FREE_RETRY"), "프리볼: 첫 미스는 한 번 더")
	r.shot(0)
	check(r.current == 0 and not r.free_ball, "또 미스 → 차례 넘김, 프리볼 없음")

	# 빈 곳 = 미스 (프리볼 없음) / 밖·LOST·홀컵 = 파울 + 프리볼
	r = broken_rules(2)
	r.shot(0)
	check(r.current == 1 and not r.free_ball, "빈 곳 = 미스, 프리볼 없음")
	for kind in ["OUT", "LOST", "HOLE"]:
		r = broken_rules(2)
		ev = r.shot(-1 if kind == "OUT" else 0, kind)
		check(r.current == 1 and r.free_ball and has_event(ev, "FOUL"), "%s = 파울 + 프리볼" % kind)
	r = broken_rules(2)
	r.shot(-1)
	check(r.current == 1 and r.free_ball, "당구대 밖(-1)도 파울")

	# 사용자 예시: A·B 둘 다 띠공, A 가 띠 6개, B 가 7개째 넣고 8번 → B 홀 승리
	r = EightBallRules.new(2)
	r.break_shot(true, [9])         # A = STRIPE
	for n in [10, 11, 12, 13, 14]:
		r.shot(n)                   # A 가 6개째까지
	r.shot(0)                       # A 미스 → B
	check(r.current == 1, "A 미스 → B 차례")
	r.shot(15)                      # B 가 종류 없는데 15번 → STRIPE, 7개째 (누가 넣었든)
	check(r.groups[1] == "STRIPE" and r.remaining("STRIPE") == 0, "B 도 띠공, 띠공 다 들어감")
	# 색깔공은 아직 남았지만 B 는 띠 종류라 8번 자격 있음
	check(r.can_hit_eight(1) and r.playable_balls(1) == [8], "B 는 8번을 칠 수 있음")
	ev = r.shot(8)
	check(r.winner == 1 and has_event(ev, "HOLE_WIN") and r.is_over(), "B 홀 승리")

	# 띠 7개가 아직 남았는데 8번 → 8번 일찍 탈락 / 초보 모드면 파울만
	r = broken_rules(2, [9])
	ev = r.shot(8)
	check(r.eliminated[0] and r.winner == 1 and r.on_table.has(8), "8번 일찍 → 탈락, 8번 그대로")
	r = EightBallRules.new(2)
	r.beginner_mode = true
	r.break_shot(true, [9])
	ev = r.shot(8)
	check(not r.eliminated[0] and r.winner == -1 and r.current == 1 and r.free_ball and has_event(ev, "FOUL"), "초보 모드: 파울만")
	# 프리볼로도 8번 일찍은 못 막아요
	r = EightBallRules.new(3)
	r.break_shot(true, [])
	r.shot(0)  # P2 미스 → P3
	r.shot(-1)  # P3 파울 → P1 프리볼
	check(r.current == 0 and r.free_ball, "P1 프리볼")
	r.shot(8)
	check(r.eliminated[0], "프리볼이어도 8번 일찍은 탈락")

	# 종류 없는 사람: 8번 말고 다른 공이 있으면 8번은 일찍
	r = EightBallRules.new(2)
	r.break_shot(true, [])
	check(not r.can_hit_eight(1) and r.playable_balls(1).size() == 14 and not r.playable_balls(1).has(8), "종류 없으면 8번 뺀 모든 공")

	# 3명 중 2명 탈락 → 남은 1명 홀 승리, 탈락한 사람은 건너뜀
	r = EightBallRules.new(3)
	r.break_shot(true, [])          # P1 → P2
	check(r.current == 1, "P2 차례")
	r.shot(2)                        # P2 SOLID 계속
	r.shot(8)                        # P2 8번 일찍 → 탈락 → P3
	check(r.eliminated[1] and r.current == 2 and r.winner == -1, "P2 탈락 → P3 (P1 도 아직)")
	r.shot(0)                        # P3 미스 → P1 (P2 건너뜀)
	check(r.current == 0, "탈락한 사람은 차례에서 건너뜀")
	r.shot(3)                        # P1 종류 없음 → SOLID
	r.shot(8)                        # P1 8번 일찍 → 탈락 → P3 남음
	check(r.winner == 2 and r.is_over(), "한 명만 남으면 승리")

	# 1명: 타수 세기, 파울·미스도 1타, 차례 안 넘어감
	r = EightBallRules.new(1)
	r.break_shot(true, [3])
	r.shot(0)
	r.shot(-1)
	r.shot(10)
	check(r.shots[0] == 4 and r.current == 0 and not r.free_ball, "혼자: 타수 4, 계속 자기 차례")
	check(r.groups[0] == "SOLID", "혼자: 처음 넣은 공 종류")
	ev = r.shot(10)
	r = EightBallRules.new(1)
	r.break_shot(true, [3])
	ev = r.shot(8)
	check(r.failed and has_event(ev, "HOLE_FAIL") and r.winner == -1, "혼자: 8번 일찍 = 홀 실패")

	# 무작위 고정
	r = EightBallRules.new(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	r.eight_chance = 0.0
	var ok_no_eight := true
	for i in 200:
		var list := r.roll_break(rng, range(1, 16))
		ok_no_eight = ok_no_eight and not list.has(8) and list.size() <= 3
	check(ok_no_eight, "8번 확률 0 이면 8번 안 들어가고 최대 3개")
	r.eight_chance = 1.0
	check(r.roll_break(rng, range(1, 16)).has(8), "8번 확률 1 이면 꼭 8번")
	check(r.roll_break(rng, range(1, 16), false).is_empty(), "일리걸이면 아무것도 없음")

	_option_tests()
	_match_tests()
	# RUN_OUT: 한 차례에 내 종류를 모두 넣고 8번까지
	r = EightBallRules.new(2)
	r.break_shot(true, [])          # 아무것도 안 들어감 → P2 차례
	r.shot(3)                       # P2 가 3번(단색) 넣음 → 종류 정해짐, 계속
	var cur := r.current
	for n in [1, 2, 4, 5, 6, 7]:
		r.shot(n)
	ev = r.shot(8)
	check(r.winner == cur and has_event(ev, "RUN_OUT") and not has_event(ev, "BREAK_AND_RUN"), "RUN_OUT: 한 차례에 8번까지")
	# 중간에 미스해서 차례가 넘어갔다 돌아오면 RUN_OUT 이 아니에요 (한 차례가 끊김)
	r = EightBallRules.new(2)
	r.break_shot(true, [])
	cur = r.current
	r.shot(3)
	r.shot(0)                       # 미스 → 차례 넘김
	r.shot(0)                       # 상대도 미스 → 다시 내 차례
	for n in [1, 2, 4, 5, 6, 7]:
		r.shot(n)
	ev = r.shot(8)
	check(r.winner == cur and has_event(ev, "RUN_OUT"), "RUN_OUT: 새 차례에 남은 공을 다 넣으면 인정")
	# BREAK_AND_RUN: 브레이크에서 공이 들어가고 이어서 8번까지 한 차례
	r = EightBallRules.new(2)
	r.break_shot(true, [3])
	for n in [1, 2, 4, 5, 6, 7]:
		r.shot(n)
	ev = r.shot(8)
	check(has_event(ev, "BREAK_AND_RUN") and not has_event(ev, "RUN_OUT"), "BREAK_AND_RUN: 브레이크부터 한 차례")
	# 8번만 넣고 이기는 경우: 그 차례에 넣은 공이 있으면 RUN_OUT, 파울 뒤에는 아님
	r = EightBallRules.new(2)
	r.break_shot(true, [3])
	r.shot(10)                      # 파울 (다른 종류) → 차례 넘김, 기록 끊김
	check(r.turn_pockets == 0 and not r.turn_is_break, "파울하면 한 차례 기록이 지워져요")
	print("통과 %d개, 실패 %d개" % [passed, failed])
	if failed == 0:
		print("모두 통과!")
	quit(1 if failed > 0 else 0)


func _match_tests() -> void:
	# 9홀 점수: 승자 +1, 다음 홀 브레이크 = 지난 승자, 9홀 뒤 공동 우승
	var m := PoolMatch.new(2)
	check(m.hole == 1 and m.rules.current == 0, "첫 홀은 1번 사람이 브레이크")
	m.finish_hole(1)
	check(m.scores == [0, 1] and not m.finished, "홀 승자 +1")
	m.next_hole()
	check(m.hole == 2 and m.rules.current == 1 and m.rules.on_table.size() == 15, "다음 홀 브레이크 = 지난 승자, 새 랙")
	var order := [0, 1, 0, 1, 0, 1, 0]  # 2~8 홀 승자 (홀 1 은 P2)
	for w in order:
		m.finish_hole(w)
		m.next_hole()
	check(m.hole == 9 and not m.finished, "9홀째")
	m.finish_hole(0)
	check(m.finished and m.hole_winners.size() == 9, "9홀 뒤 끝")
	# P2: 홀1·홀3·5·7(=order idx 1,3,5) ... 점수 계산
	var p1 := 0
	var p2 := 0
	for w in m.hole_winners:
		if w == 0:
			p1 += 1
		else:
			p2 += 1
	check(m.scores == [p1, p2], "점수 합")
	# 공동 우승 만들기
	var t := PoolMatch.new(3)
	for w in [0, 1, 2, 0, 1, 2, 0, 1, 2]:
		t.finish_hole(w)
		t.next_hole()
	check(t.finished and t.scores == [3, 3, 3] and t.winners() == [0, 1, 2], "공동 우승")
	var s := PoolMatch.new(2)
	for w in [0, 0, 0, 1, 1, 0, 1, 0, 1]:
		s.finish_hole(w)
		s.next_hole()
	check(s.scores == [5, 4] and s.winners() == [0], "점수 큰 사람 우승")
	# 혼자: 타수 합
	var solo := PoolMatch.new(1)
	solo.rules.break_shot(true, [3])
	solo.rules.shot(0)
	solo.finish_hole(0)
	check(solo.solo_total_shots == 2 and solo.winners() == [0], "혼자: 타수 합")


func _option_tests() -> void:
	# 연속 제한 5번 = 5번째 넣고 차례 넘김
	var r := EightBallRules.new(2)
	r.max_streak = 5
	r.break_shot(true, [9])     # P1 STRIPE (브레이크 공은 연속에 안 세요)
	for n in [10, 11, 12, 13]:
		r.shot(n)
	check(r.current == 0 and r.streak == 4, "4번째까지는 계속")
	var ev := r.shot(14)
	check(r.current == 1 and r.streak == 0 and not r.free_ball and has_event(ev, "STREAK_LIMIT"), "5번째 넣고 차례 넘김 (프리볼 없음)")
	check(ev.filter(func(e): return e["type"] == "STREAK_LIMIT")[0]["count"] == 5, "STREAK_LIMIT 에 5번")
	# 제한 없음이면 계속
	r = EightBallRules.new(2)
	r.break_shot(true, [9])
	for n in [10, 11, 12, 13, 14, 15]:
		r.shot(n)
	check(r.current == 0, "제한 없음: 계속")
	# 혼자 칠 때는 연속 제한 없음
	r = EightBallRules.new(1)
	r.max_streak = 3
	r.break_shot(true, [9])
	for n in [10, 11, 12, 13]:
		r.shot(n)
	check(r.current == 0, "혼자는 연속 제한 없음")
	# 미스하면 연속이 끊겨요
	r = EightBallRules.new(2)
	r.max_streak = 3
	r.break_shot(true, [9])
	r.shot(10)
	r.shot(11)
	r.shot(0)
	r.shot(0)
	r.shot(12)
	check(r.current == 0 and r.streak == 1, "차례가 바뀌면 연속은 0부터")
	# 프리볼 "아무 데나": 첫 실수 봐주기 없음
	r = EightBallRules.new(2)
	r.free_anywhere = true
	r.break_shot(true, [2])
	r.shot(10)  # 파울 → P2 프리볼
	check(r.current == 1 and r.free_ball, "아무 데나: 프리볼 받음")
	ev = r.shot(0)
	check(r.current == 0 and not has_event(ev, "FREE_RETRY"), "아무 데나: 미스하면 한 번 더 없이 차례 넘김")
	# 초보 모드 8번 일찍 = 파울 (다음 사람 프리볼)
	r = EightBallRules.new(2)
	r.beginner_mode = true
	r.break_shot(true, [2])
	ev = r.shot(8)
	check(not r.eliminated[0] and r.current == 1 and r.free_ball, "초보 모드: 8번 일찍 = 파울 + 다음 사람 프리볼")

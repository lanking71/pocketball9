extends SceneTree
## 받침 확인(Korean) 자동 테스트
## 실행: godot --headless -s res://tests/test_korean.gd

var passed := 0
var failed := 0


func check(got: String, want: String) -> void:
	if got == want:
		passed += 1
	else:
		failed += 1
		print("  실패: 기대 \"%s\" / 실제 \"%s\"" % [want, got])


func _initialize() -> void:
	# 받침 없는 이름 / 있는 이름
	check(Korean.i_ga("민수"), "민수가")
	check(Korean.i_ga("서준"), "서준이")
	# ㄹ · ㅇ · ㅅ 받침
	check(Korean.eul_reul("파랑 칸"), "파랑 칸을")
	check(Korean.eul_reul("별"), "별을")
	check(Korean.eul_reul("공"), "공을")
	check(Korean.eul_reul("깃발"), "깃발을")
	# 문장 속에서
	check("%s %s 켰어요!" % [Korean.i_ga("민수"), Korean.eul_reul("3칸")], "민수가 3칸을 켰어요!")
	# 끝의 기호는 건너뛰어요
	check(str(Korean.has_batchim("월!)")), "true")  # 기호는 건너뛰고 앞 글자를 봐요
	check(Korean.eun_neun("지수"), "지수는")
	check(Korean.eun_neun("공"), "공은")
	check(Korean.wa_gwa("곰"), "곰과")
	check(Korean.wa_gwa("토끼"), "토끼와")
	# 으로 / 로 (ㄹ 받침은 로)
	check(Korean.euro("집"), "집으로")
	check(Korean.euro("서울"), "서울로")
	check(Korean.euro("바다"), "바다로")
	check(Korean.euro("7"), "7로")
	# 숫자: 1(일) 3(삼) 6(육) 은 받침 있음, 2(이) 4(사) 5(오) 9(구) 는 없음
	check(Korean.i_ga("1"), "1이")
	check(Korean.i_ga("2"), "2가")
	check(Korean.i_ga("9"), "9가")
	check(Korean.i_ga(""), "가")
	# 몇 번째
	check(Korean.nth(1), "첫 번째")
	check(Korean.nth(3), "세 번째")
	check(Korean.nth(5), "다섯 번째")

	print("통과 %d개, 실패 %d개" % [passed, failed])
	print("모두 통과!" if failed == 0 else "고칠 것이 있어요")
	quit(1 if failed > 0 else 0)

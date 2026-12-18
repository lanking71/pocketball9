extends SceneTree
## 매트 창 그림을 PNG 로 저장해요 (공 번호 방향·선 안 30mm 눈으로 확인용). 창이 잠깐 떠요.
## 실행: godot --path . -s res://tools/capture_mat.gd -- 4420x1920 rot=1 dir=0 out=D:/폴더
##   매트 크기 / rot=1 매트 180도 켬(0 끔) / dir=번호 방향(0=자동, 1~4 = 0/90/180/270도) / diff=난이도(0~2) / out=저장 폴더
## 저장: mat_<크기>_rot<켬끔>_d<난이도>.png (매트 창 그대로), ..._player.png (출발 원이 아래로 오게 돌린 "치는 사람 눈" 그림)

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var mat := Vector2(4420, 1920)
	var rot := true
	var dir_index := 0
	var diff := 0
	var out := "user://captures"
	for a in OS.get_cmdline_user_args():
		if "x" in a and a.split("x")[0].is_valid_int():
			mat = Vector2(float(a.split("x")[0]), float(a.split("x")[1]))
		elif a.begins_with("rot="):
			rot = a.substr(4) == "1"
		elif a.begins_with("dir="):
			dir_index = int(a.substr(4))
		elif a.begins_with("diff="):
			diff = int(a.substr(5))
		elif a.begins_with("out="):
			out = a.substr(4)
	var tmp := ProjectSettings.globalize_path("user://").path_join("_capture_%d" % Time.get_ticks_msec())
	SettingsStore.configure(tmp.path_join("settings"), tmp.path_join("user"))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.tracker_client.enabled = false
	for i in 12:
		await process_frame
	var map: MatMapping = main.tracker_client.mapping
	map.set_mat_mm(mat)
	var start := Vector3(340.0, mat.y / 2.0, 150.0)
	map.start_zone = {"x_mm": start.x, "y_mm": start.y, "radius_mm": start.z}
	var game: PocketballGame = main.game
	game.set_setting("difficulty", diff)
	game.set_setting("number_dir", dir_index)
	main.mat_window.size = Vector2i(1920, 1080)
	main.mat_window.set_rotated(rot)
	main.live_table.rotated = rot
	main._on_setup_start(2, ["penguin", "seal"])
	await create_timer(4.0).timeout
	var label := "mat_%dx%d_rot%d_d%d_n%d" % [int(mat.x), int(mat.y), 1 if rot else 0, diff, dir_index]
	DirAccess.make_dir_recursive_absolute(out)
	var image: Image = main.mat_window.get_texture().get_image()
	image.save_png(out.path_join(label + ".png"))
	# 모니터(메인 창) 그림: 작은 당구대 부분만 잘라서도 저장해요
	var monitor: Image = root.get_texture().get_image()
	monitor.save_png(out.path_join(label + "_monitor.png"))
	var lt: Rect2 = Rect2(main.live_table.global_position, main.live_table.size)
	var wscale := Vector2(monitor.get_size()) / Vector2(root.size)
	var crop := Rect2i(Vector2i(lt.position * wscale), Vector2i(lt.size * wscale)).intersection(Rect2i(Vector2i.ZERO, monitor.get_size()))
	if crop.size.x > 0 and crop.size.y > 0:
		monitor.get_region(crop).save_png(out.path_join(label + "_livetable.png"))
	# 치는 사람 눈: 출발 원 쪽이 아래로 오게 돌려요 (원이 이미지 왼쪽이면 반시계 90도, 오른쪽이면 시계 90도)
	var circle_px := map.mm_to_pixel(Vector2(start.x, start.y))
	var player := image.duplicate() as Image
	var circle_left: bool = (circle_px.x < 960.0) != rot
	player.rotate_90(COUNTERCLOCKWISE if circle_left else CLOCKWISE)
	player.save_png(out.path_join(label + "_player.png"))
	print("저장: ", label, " 공 지름 ", game.table.ball_radius * 2.0, " 출발 원 화면 x=", circle_px.x, " (왼쪽이면 반시계)", circle_left)
	main.queue_free()
	await process_frame
	quit(0)

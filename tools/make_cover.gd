extends SceneTree
## 런처 카드 그림(cover.png 600x800)과 큰 모니터 소개 그림(preview.png 1920x1080)을 코드로 그려요. 글자는 없어요 (런처가 이름을 써 줘요).
## 어두운 초록 당구대 위 세모 랙 공 15개(게임과 같은 BallArt) + 흰 골프공 + 돌고래.
## 다시 만들기 (창이 잠깐 떠요):  godot --path . -s res://tools/make_cover.gd

class Art extends Control:
	var wide := false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# 어두운 바탕 + 가운데 초록 빛
		draw_rect(Rect2(0, 0, w, h), Color(0.02, 0.05, 0.04))
		for i in 10:
			draw_circle(Vector2(w * 0.5, h * (0.6 if not wide else 0.55)), (w if not wide else h) * (0.9 - i * 0.07), Color(0.1, 0.45, 0.25, 0.035))
		# 당구대 (나무 테두리 + 초록 천 + 포켓 6개)
		var table := Rect2(w * 0.06, h * 0.45, w * 0.88, h * 0.42) if not wide else Rect2(w * 0.05, h * 0.3, w * 0.9, h * 0.6)
		var frame := table.size.y * 0.07
		var wood := StyleBoxFlat.new()
		wood.bg_color = Color(0.36, 0.18, 0.07)
		wood.border_color = Color(0.6, 0.35, 0.15)
		wood.set_border_width_all(4)
		wood.set_corner_radius_all(int(frame * 1.2))
		wood.shadow_color = Color(0, 0, 0, 0.6)
		wood.shadow_size = 24
		draw_style_box(wood, table.grow(frame))
		var felt := table
		draw_rect(felt, Color(0.04, 0.34, 0.17))
		draw_rect(felt.grow(-6), Color(0.06, 0.4, 0.2, 0.6), false, 3.0)
		var pocket_r := frame * 0.95
		for pt in [felt.position, Vector2(felt.get_center().x, felt.position.y), Vector2(felt.end.x, felt.position.y),
				Vector2(felt.position.x, felt.end.y), Vector2(felt.get_center().x, felt.end.y), felt.end]:
			draw_circle(pt, pocket_r, Color.BLACK)
		# 세모 랙 (5줄, 오른쪽에 꼭짓점이 왼쪽)
		var r := felt.size.y / 11.5
		var row_step := r * sqrt(3.0)
		var apex := Vector2(felt.end.x - r * 2.0 - row_step * 4.0, felt.get_center().y)
		var numbers := [1, 9, 2, 10, 8, 3, 11, 4, 12, 5, 13, 6, 14, 7, 15]
		var k := 0
		for row in 5:
			for col in row + 1:
				var c := apex + Vector2(row * row_step, (col - row / 2.0) * 2.0 * r)
				draw_circle(c + Vector2(r * 0.15, r * 0.25), r, Color(0, 0, 0, 0.35))
				BallArt.draw(self, numbers[k], c, r, 1.0, Callable(), 1.0)
				k += 1
		# 흰 골프공 + 굴러온 꼬리
		var golf := Vector2(felt.position.x + felt.size.x * 0.3, felt.get_center().y + r * 0.2)
		var gr := r * 0.62
		for i in 12:
			var a := 1.0 - i / 12.0
			draw_circle(golf - Vector2(i * gr * 0.7, i * gr * 0.1), gr * (1.0 - i * 0.05), Color(1, 1, 1, 0.1 * a))
		draw_circle(golf + Vector2(gr * 0.15, gr * 0.25), gr, Color(0, 0, 0, 0.35))
		draw_circle(golf, gr, Color(0.97, 0.97, 1.0))
		draw_arc(golf, gr, 0.0, TAU, 32, Color(0.75, 0.8, 0.9), 2.0)
		for d in [Vector2(-0.3, -0.3), Vector2(0.25, -0.1), Vector2(-0.1, 0.3), Vector2(0.3, 0.3), Vector2(-0.45, 0.1)]:
			draw_circle(golf + d * gr, gr * 0.09, Color(0.78, 0.82, 0.92))
		draw_circle(golf + Vector2(-gr * 0.35, -gr * 0.4), gr * 0.2, Color(1, 1, 1, 0.9))
		# 돌고래 (런처 목소리와 같은 친구)
		var dolphin_r := h * 0.155 if not wide else h * 0.2
		var dolphin_at := Vector2(w * 0.5, h * 0.25) if not wide else Vector2(w * 0.5, h * 0.15)
		draw_circle(dolphin_at, dolphin_r * 1.5, Color(1.0, 0.9, 0.5, 0.1))
		SeaFriends.draw(self, "dolphin", dolphin_at, dolphin_r, "happy", 0.35)
		# 위쪽 조명 (노란 빛 원뿔 3개)
		for i in 3:
			var x := w * (0.2 + 0.3 * i)
			draw_polygon(PackedVector2Array([Vector2(x - 20, 0), Vector2(x + 20, 0), Vector2(x + 180, h * 0.5), Vector2(x - 180, h * 0.5)]),
				PackedColorArray([Color(1, 0.92, 0.5, 0.12), Color(1, 0.92, 0.5, 0.12), Color(1, 0.92, 0.5, 0.0), Color(1, 0.92, 0.5, 0.0)]))
		draw_rect(Rect2(0, 0, w, h), Color(0.9, 0.75, 0.3, 0.5), false, 6.0)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := ProjectSettings.globalize_path("res://launcher")
	for item in [["cover.png", Vector2i(600, 800), false], ["preview.png", Vector2i(1920, 1080), true]]:
		var viewport := SubViewport.new()
		viewport.size = item[1]
		viewport.transparent_bg = false
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var art := Art.new()
		art.wide = item[2]
		art.size = Vector2(item[1])
		viewport.add_child(art)
		root.add_child(viewport)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		image.save_png(out.path_join(item[0]))
		print("저장: ", item[0], " ", image.get_size())
		viewport.queue_free()
	quit()

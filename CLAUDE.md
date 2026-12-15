# CLAUDE.md — 퍼팅 게임 템플릿 작업 안내

Claude Code 가 이 저장소에서 일할 때 먼저 읽는 파일이에요.

## 1. 가장 중요한 규칙: 설명은 아주 쉽게

- 사용자는 **처음 배우는 초보 프로그래머**예요. 설명은 **한국어로, 초등학생도 알아듣게** 해요.
- 코드를 고친 뒤에는 **무엇을, 왜 고쳤는지, 어떻게 확인하는지** 알려 줘요.
- 코드 주석도 쉬운 한국어로 써요.
- 사용자가 직접 할 일(Godot 버튼, GitHub Desktop)은 **1, 2, 3 순서**로 알려 줘요.

## 2. 새 게임 시작 방법

1. 이 템플릿으로 새 저장소를 만들고 내 PC 에 받아요. (`README.md` 참고)
2. `tools/install_hooks.bat` 를 한 번 더블클릭해요. (커밋 전에 테스트가 돌아요)
3. **`launcher/game.json` 부터 채워요.** `id`(영어 소문자·숫자·_), `name`, `exe`, `category`, `players` 는 꼭, `version`·`added`·`cover`·`preview` 도 채워요.
   ⚠ **`id` 는 한 번 정하면 절대 안 바꿔요** (런처의 인기 순위·최근 기록이 이 이름으로 세어져요).
   그다음 `python tools/make_cover.py` 로 기본 카드 그림을 만들어요. (게임 이름이 큰 글씨로 들어가요)
   게임 이름 바꾸기: `project.godot` 의 `config/name`, `export_presets.cfg` 의 `export_path`·`product_name`·`file_description`.
4. 규칙 만들기: `scripts/game/example_game.gd` 를 복사해 `scripts/game/내게임.gd` 를 만들고 `class_name` 을 바꿔요.
   `MatGame` 의 `title / reset / relayout / ball_stopped / ball_lost` 를 채워요.
5. `scripts/main.gd` 의 `const GAME := preload(...)` 한 줄을 새 파일로 바꿔요.
6. `tests/test_example_game.gd` 를 복사해 새 게임의 테스트를 만들어요.
7. 처음 메뉴와 우승 화면에 `LauncherLink` 를 붙여요. (아래 "런처에 붙이기")
8. 가짜 볼트래커의 칸 배치(`tools/mock_golf_tracker.py` 의 `cell_center_mm`)를 새 배치에 맞춰요.
9. 게임 규칙(점수, 인원, 기회 수)은 **만들기 전에 사용자에게 물어봐요.**

## 3. 폴더 지도

| 폴더 / 파일 | 내용 |
| --- | --- |
| `scripts/main.gd` | 껍데기: 창, 볼트래커, 매트 맞추기, 설정, 소리를 이어 줘요 |
| `scripts/core/` | 어느 게임이든 그대로 쓰는 부품. **게임 때문에 고치지 않아요** |
| `scripts/game/` | 게임 규칙. **새 게임은 여기만 바꿔요** |
| `scripts/core/launcher_link.gd`, `launcher_idle.gd` | 런처 연결 도구: 🏠 버튼, 끄기 순서, 3분 자동 종료 (`--from-launcher` 쪽지가 있을 때만) |
| `launcher/` | 런처용 파일: `game.json`(게임 정보), `cover.png`(600×800), `preview.png`(1920×1080), `voice_start.mp3` |
| `assets/` | 출발 원 그림, 공통 효과음. 음성은 `assets/voices/` (만들면 생겨요) |
| `tests/` | 자동 테스트 |
| `tools/` | 가짜 볼트래커, 효과음·음성 만들기, 카드 그림 만들기(`make_cover.py`), `game.json` 검사(`check_game_json.py`, 런처 저장소 것 그대로), 테스트 실행 (`.gdignore` 지우지 않기) |
| `.claude/commands/` | `/test`, `/export`, `/voices` |
| `.githooks/` | 커밋 전 검사 |

### 창 3개

| 창 | 어디에 | 보여 주는 것 |
| --- | --- | --- |
| MatWindow | 프로젝터 → 매트 | 게임 그림만 (검은 바탕, **글자 없음**) |
| 메인 창 | 모니터 2 (**기본 세로**) | 제목, 안내, 결과 |
| ControlWindow | 터치 모니터 (있으면) | 큰 버튼, 설정, 연결 상태 (**키보드가 없어요**) |

## 4. golf_traker (볼트래커) 연결 — 꼭 지킬 것

- 엔진 = 서버, 게임 = 손님. **TCP `127.0.0.1:9000`**, 한 줄에 JSON 하나 (`PROTOCOL.md v2.6`).
- `HELLO`(매트 크기, 출발 구역, 홀컵), `STATUS`(굴러가는 공), `RESULT`(`STOP`/`HOLE_IN`/`LOST`)를 받아요.
- 좌표는 매트 **왼쪽 위가 (0,0)**, 단위 mm.
- ⛔ 게임에서 `ALIGN`, `SET_ADDR` 같은 **명령을 보내지 않아요.**
- ⛔ golf_traker 코드는 **먼저 물어보지 않고 고치지 않아요.**

## 4-1. 런처에 붙이기 (퍼터존 게임 천국)

런처는 게임을 `게임.exe -- --from-launcher` 로 켜요. 이 쪽지(`--from-launcher`)가 **있을 때만** 아래가 생겨요. 쪽지 없이 켜면 지금과 똑같아요.
게임이 꺼지면 런처가 알아서 돌아오니, 게임은 **끄기만** 하면 돼요. 규칙 전체는 런처 저장소의 `docs/GAME_SIDE.md`.

- **처음 메뉴** (인원·레벨 고르는 화면): 큰 "🏠 다른 게임 고르기" 버튼 (높이 100 이상). 3분 동안 아무도 안 만지면 저절로 끄기 (게임 하는 중에는 세지 않아요).
- **우승 화면**: 버튼 두 개 — "↻  같은 게임 또 하기" (처음 메뉴로 돌아가기) / "🏠  다른 게임 고르기" (끄기).
- **끄는 순서**: ① 설정 저장 → ② 볼트래커 끊기 → ③ 끄기. (`LauncherLink.on_before_quit` 로 등록한 순서대로 해요. `main.gd` 의 `_setup_launcher` 가 해 줘요)
- "그만두기"(게임 중 처음 메뉴로 돌아가기)는 그대로예요. 끄는 버튼이 아니에요.

예제 (처음 메뉴 화면을 만드는 곳에서):

```gdscript
# 처음 메뉴: 쪽지가 없으면 null 이라서 아무것도 안 생겨요
var home := LauncherLink.add_home_button(menu_layer, Rect2(60, 1500, 960, 120))

# 처음 메뉴가 보일 때만 3분을 세요 (게임 하는 중에는 false)
LauncherLink.watch_idle(self, func() -> bool: return menu_layer.visible)
```

```gdscript
# 우승 화면: 두 버튼
var again := Button.new()            # ↻  같은 게임 또 하기 → 처음 메뉴로
again.text = "↻  같은 게임 또 하기"
again.pressed.connect(show_first_menu)
win_layer.add_child(again)
LauncherLink.add_home_button(win_layer, Rect2(60, 1300, 960, 120))   # 🏠  다른 게임 고르기 → 끄기
```

- 매트 창·터치 창을 만지는 것도 "만졌다" 예요. 다른 창의 입력은 `LauncherIdle.touch()` 로 알려 줘요 (`main.gd` 의 `_on_window_input` 참고).
- 예시 게임은 처음 메뉴가 없어서 `main.gd` 터치 버튼 층에 🏠 버튼을 한 번 붙이고, 3분 감시는 "항상 true" 자리표시예요. 새 게임에서는 "처음 메뉴가 보일 때만 true" 로 바꿔요.
- `LauncherLink.quit_action`(진짜 끄는 일)은 **시험에서만** 바꿔 끼워요.
- 내보내기(`/export`)는 `D:\<id>_release` 에 exe 와 `launcher/` 의 파일을 같이 넣고 `check_game_json.py --strict` 로 검사해요. `settings\` 는 건드리지 않아요.

## 5. 시험

- 전체 테스트: `python tools/run_tests.py` (커밋 전에 자동으로도 돌아요)
- 볼트래커 없이: `python tools/mock_golf_tracker.py` → `1 3`, `mm 2000 900`, `gap 1 2`, `other 1 2`, `lost`, `q`
  (진짜 볼트래커와 같은 포트라 **둘을 같이 켜지 않아요**)
- 마우스: 매트 창 왼쪽 클릭 = 공이 멈춤

## 6. 키보드

F2 설정 · F11 시험/실전 · C 매트 맞추기(Tab, Backspace, A, Z) · K 모서리 표시 · R 다시 하기 · S 소리 · V 음성.
새 키는 겹치지 않게 만들고, 터치 모니터에서도 필요하면 버튼을 만들어요.

## 7. 코드 약속

- 움직임은 `Tween`.
- 설정 저장은 **`SettingsStore` 로만** (exe 옆 `settings/`, 에디터에서는 `user://`). **`settings/` 는 지우거나 커밋하지 않아요.**
- 위치는 **매트 mm** 로 계산하고 `MatMapping` 으로 화면 픽셀로 바꿔요. 그리는 곳과 판정하는 곳이 같은 계산을 써야 해요.
- 새로 내보낼 때 `scripts/core/game_version.gd` 의 `VERSION` 을 올려요.
- 새 `.gd` 의 `.uid`, 그림·소리의 `.import` 도 같이 커밋해요. `.godot/`, `export/`, `*.exe` 는 올리지 않아요.
- ⛔ **`.env`(API 키)는 올리지도 열어 보지도 않아요.** 키는 `.env` 의 `ELEVENLABS_API_KEY` 에서 도구만 읽어요.
- 사용자가 고른 것(규칙, 크기, 화면 배치)을 바꾸기 전에는 **먼저 물어봐요.**

## 8. 일하는 순서

1. GitHub Desktop 에서 **Pull** 했는지 확인해요.
2. 작은 것 하나씩 고치고, 테스트를 돌려요.
3. 커밋 메시지는 쉬운 한국어 한 줄.
4. **커밋·Push 는 사용자가 해요.** Claude 는 부탁받았을 때만 git 을 써요.

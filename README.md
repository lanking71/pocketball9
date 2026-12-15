# 퍼팅 게임 템플릿

프로젝터 퍼팅 게임을 새로 만들 때 쓰는 **밑판**이에요. (Godot 4.7, GDScript)
볼트래커(golf_traker) 연결, 매트 맞추기, 궤적과 기록, 설정 저장·백업, F2 메뉴, 화면 나누기, 가짜 볼트래커, 소리 도구, exe 내보내기 설정, 자동 테스트가 들어 있어요.

## 바로 실행해 보기

1. Godot 4.7 에서 `project.godot` 를 열어요.
2. 오른쪽 위 ▶ 를 눌러요.
3. 매트 창을 클릭하면 공이 거기 멈춘 것으로 보고 칸이 켜져요.
4. 볼트래커처럼 시험하려면 명령 창에서 `python tools/mock_golf_tracker.py` 를 켜고 `1 2` 를 입력해요.

## 새 게임 만들기

1. 아래 "템플릿으로 쓰기" 로 새 저장소를 만들어요.
2. `tools/install_hooks.bat` 를 한 번 더블클릭해요.
3. **`launcher/game.json` 부터 채워요.** (`id` 는 한 번 정하면 절대 안 바꿔요. 런처 기록이 이 이름으로 세어져요)
4. 처음 메뉴·우승 화면에 `LauncherLink` 를 붙여요. (예제 코드는 `CLAUDE.md` 의 "런처에 붙이기")
5. `CLAUDE.md` 의 "새 게임 시작 방법" 을 따라 해요. (Claude Code 에게 "CLAUDE.md 보고 새 게임 만들자" 라고 해도 돼요)

## 런처 ("퍼터존 게임 천국") 연결

런처는 게임을 `게임.exe -- --from-launcher` 로 켜요. 이 쪽지가 있으면 🏠 "다른 게임 고르기" 버튼이 보이고, 처음 메뉴에서 3분 동안 아무도 안 만지면 저절로 꺼져요. 쪽지가 없으면 평소와 똑같아요.

직접 확인하기: Godot 위쪽 메뉴 **Debug → Customize Run Instances** 에서 Launch Arguments 에 `-- --from-launcher` 를 넣고 ▶ → 🏠 버튼이 보여요. 넣지 않고 ▶ 하면 안 보여요.

## 템플릿으로 쓰기

**한 번만 (이 저장소에서)**
1. GitHub 에서 이 저장소를 열고 **Settings** 를 눌러요.
2. **General** 화면 위쪽의 **Template repository** 에 체크해요.

**새 게임마다**
1. 이 저장소 첫 화면에서 초록색 **Use this template → Create a new repository**.
2. 새 이름을 쓰고, 공개(Public)인지 비공개(Private)인지 고른 뒤 **Create repository**.
3. GitHub Desktop → File → Clone repository → 새 저장소를 받아요.

템플릿으로 만든 저장소는 그때 모습을 **복사**한 것이에요. 나중에 템플릿을 고쳐도 자동으로 따라오지 않아요.

## 비밀 키

AI 음성·효과음을 만들 때만 필요해요. 프로젝트 폴더에 `.env` 파일을 만들고 `ELEVENLABS_API_KEY=내_키` 한 줄을 넣어요. 이 파일은 GitHub 에 올라가지 않아요.

자세한 사용법은 `docs/MANUAL.md` 를 보세요.

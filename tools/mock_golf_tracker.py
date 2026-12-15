"""가짜 golf_traker 엔진: 볼트래커와 같은 통신 규격(PROTOCOL.md v2.6)으로 결과를 보내요.

카메라·매트 없이 Godot 게임이 golf_traker 메시지를 잘 받는지 시험할 때 써요.
진짜 볼트래커(볼트래커.exe / run_ui.bat / run_sim.bat)와 같은 포트 9000 을 쓰니까
**둘을 동시에 켜지 마세요.** 파이썬 기본 기능만 써서 설치할 것이 없어요.

실행:  python tools/mock_golf_tracker.py
입력 예 (포켓볼 퍼팅):
  b1 ~ b15     → 그 공 위에 멈춤 (게임이 저장한 mock_balls.json 에서 공 자리를 읽어요)
  break        → 랙 영역(1번 공 앞쪽)에 멈춤 → 공이 흩어져요
  miss         → 당구대 안 빈 곳에 멈춤
  out          → 당구대 밖(매트 안)에 멈춤
  lost         → 매트 밖으로 나감 (LOST)
  hole         → 홀컵에 들어감 (HOLE_IN)
  2000 900     → 매트 (2000mm, 900mm) 에서 멈춤 (mm 2000 900 도 돼요)
  cancel       → 자리만 고침 (TRACK CANCEL, 결과 없음)
  q            → 끝내기

※ 위치는 모두 매트 mm 라서, Godot 에서 매트 좌표 맞추기(C 키)를 해도 그대로 맞아요.
"""

import json
import sys
import socket
import threading
import time

HOST = "127.0.0.1"
PORT = 9000

MAT_W_MM, MAT_H_MM = 4420, 1920
# 시뮬레이터 매트처럼 작은 매트로 시험하려면:  python tools/mock_golf_tracker.py --mat 3000x1000
for _i, _arg in enumerate(sys.argv):
    if _arg == "--mat" and _i + 1 < len(sys.argv):
        MAT_W_MM, MAT_H_MM = (int(v) for v in sys.argv[_i + 1].lower().split("x"))
START_ZONE = {"x_mm": 375.2, "y_mm": 956.4, "radius_mm": 150.0}
HOLES = [{"id": 1, "x_mm": 4257.0, "y_mm": 996.0}]

# 포켓볼 퍼팅의 공 자리는 게임이 mock_balls.json 으로 저장해요. 여기서는 그 파일을 읽어서 써요.
# (게임을 에디터로 켜면 %APPDATA%/Godot/app_userdata/<게임 이름>/, exe 로 켜면 exe 옆 settings/ 에 생겨요)
import glob
import os

MOCK_FILE = "mock_balls.json"
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))


def find_balls_file():
    """가장 최근에 저장된 mock_balls.json 을 찾아요 (없으면 None)."""
    candidates = [os.path.join(ROOT, "settings", MOCK_FILE)]
    appdata = os.environ.get("APPDATA", "")
    if appdata:
        candidates += glob.glob(os.path.join(appdata, "Godot", "app_userdata", "*", MOCK_FILE))
    found = [c for c in candidates if os.path.isfile(c)]
    return max(found, key=os.path.getmtime) if found else None


def load_balls():
    """공 자리 파일을 읽어요. 없거나 깨졌으면 None."""
    path = find_balls_file()
    if not path:
        return None
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def spot_for(command: str, data: dict):
    """명령 -> (멈출 자리 mm, 메모). 안 되면 (None, 이유 글)."""
    table = data["table"]
    tx, ty, tw, th = table
    balls = {int(k): v for k, v in data["balls"].items()}
    if command.startswith("b") and command[1:].isdigit():
        n = int(command[1:])
        if n not in balls:
            return None, f"{n}번 공은 없는 공이에요 (이미 들어갔어요)"
        return tuple(balls[n]), ""
    if command == "break":
        if data["broken"]:
            return None, "이미 흩어졌어요 (게임에서 R 키로 처음부터)"
        if 1 in balls:
            return (balls[1][0] - 100.0, balls[1][1]), ""  # 1번 공 바로 앞쪽
        return tuple(data["rack"]["center"]), ""
    if command == "miss":
        reach = data["hit_distance"] + 60.0
        y_mid = ty + th / 2
        for dx in range(400, int(tw), 100):
            for dy in (0, 200, -200, 400, -400, 600, -600):
                p = (tx + dx, y_mid + dy)
                if ty + 150 < p[1] < ty + th - 150 and all(
                        (p[0] - b[0]) ** 2 + (p[1] - b[1]) ** 2 > reach ** 2 for b in balls.values()):
                    return p, ""
        return None, "빈 곳을 못 찾았어요"
    if command == "out":
        return (max(50.0, tx - 200.0), ty + th / 2), ""  # 매트 안, 당구대 왼쪽 밖
    return None, ""


clients: list[socket.socket] = []
lock = threading.Lock()


def now_ms() -> int:
    return int(time.time() * 1000)


def send(sock: socket.socket, message: dict) -> None:
    data = (json.dumps(message, ensure_ascii=False) + "\n").encode("utf-8")
    try:
        sock.sendall(data)
    except OSError:
        with lock:
            if sock in clients:
                clients.remove(sock)


def broadcast(message: dict) -> None:
    with lock:
        targets = list(clients)
    for sock in targets:
        send(sock, message)


def status(state: str, x=None, y=None, t=None) -> dict:
    return {"cmd": "STATUS", "state": state, "calibrated": True, "camera": "OK",
            "x": x, "y": y, "t": t, "ts": now_ms(), "frame": 0}


def accept_loop(server: socket.socket) -> None:
    while True:
        try:
            sock, addr = server.accept()
        except OSError:
            return
        with lock:
            clients.append(sock)
        print(f"\n  [접속] {addr[0]}:{addr[1]}")
        send(sock, {"cmd": "HELLO", "version": "2.6", "state": "READY", "calibrated": True,
                    "camera": "OK", "profile": "mock", "frame_w": 1920, "frame_h": 1080,
                    "holes": HOLES, "auto": True, "start_zone": START_ZONE,
                    "mat_w_mm": MAT_W_MM, "mat_h_mm": MAT_H_MM, "sim": True})
        send(sock, status("READY"))
        # 앱이 보내는 명령은 읽기만 하고 무시해요 (PING 만 대답)
        threading.Thread(target=read_loop, args=(sock,), daemon=True).start()


def read_loop(sock: socket.socket) -> None:
    buffer = b""
    while True:
        try:
            data = sock.recv(4096)
        except OSError:
            break
        if not data:
            break
        buffer += data
        while b"\n" in buffer:
            line, buffer = buffer.split(b"\n", 1)
            try:
                message = json.loads(line)
            except ValueError:
                continue
            print(f"\n  [앱 → 엔진] {message}")
            if message.get("cmd") == "PING":
                send(sock, {"cmd": "PONG"})
    with lock:
        if sock in clients:
            clients.remove(sock)
    print("\n  [접속 끊김]")


# "다른 공" 이 놓여 있는 자리 (매트 mm)
OTHER_BALL_MM = (1500.0, 300.0)


def putt(stop_mm, reason: str = "STOP", hole=None, other=None, gap=False) -> None:
    """공 놓기 → 퍼팅 → 굴러감 → 결과 순서로 메시지를 보내요."""
    sx, sy = START_ZONE["x_mm"], START_ZONE["y_mm"]
    broadcast({"cmd": "INIT", "event": "AUTO", "x": sx, "y": sy})
    broadcast(status("ARMED", sx, sy))
    time.sleep(0.5)
    broadcast({"cmd": "TRACK", "event": "START", "ts": now_ms()})
    if reason == "CANCEL":
        time.sleep(0.3)
        broadcast({"cmd": "TRACK", "event": "CANCEL", "reason": "READDRESS"})
        broadcast(status("ARMED", sx, sy))
        return
    tx, ty = stop_mm if stop_mm else (MAT_W_MM + 200, sy)
    # 진짜 공처럼 살짝 휘어지는 길을 만들어요 (가운데에서 옆으로 150mm 볼록)
    steps = 45
    path = []
    dx, dy = tx - sx, ty - sy
    length = max(1.0, (dx * dx + dy * dy) ** 0.5)
    nx, ny = -dy / length, dx / length
    for i in range(1, steps + 1):
        k = 1 - (1 - i / steps) ** 2          # 처음엔 빠르고 끝에선 느려져요
        bend = 150 * 4 * k * (1 - k)
        x = sx + dx * k + nx * bend
        y = sy + dy * k + ny * bend
        inside = 0 <= x <= MAT_W_MM and 0 <= y <= MAT_H_MM
        if gap and i > 30:
            broadcast(status("TRACKING", None, None, round(i / 30, 3)))  # 카메라가 공을 놓침
            time.sleep(1 / 30)
            continue
        broadcast(status("TRACKING", round(x, 1) if inside else None, round(y, 1) if inside else None,
                         round(i / 30, 3)))
        if inside:
            path.append([round(x, 1), round(y, 1), round(i / 30, 3)])
        if i == 4:
            broadcast({"cmd": "TRACK", "event": "LAUNCH", "speed": 1500.0, "angle": 0.0})
        time.sleep(1 / 30)
    if gap:
        # 멈춘 공을 다시 찾음
        for i in range(1, 11):
            broadcast(status("TRACKING", round(tx, 1), round(ty, 1), round((steps + i) / 30, 3)))
            time.sleep(1 / 30)
        path.append([round(tx, 1), round(ty, 1), round((steps + 1) / 30, 3)])
    if other:
        # 진짜 볼트래커처럼: 멈출 때 검출이 다른 공으로 옮겨 가서 STATUS·points·stop 이 모두 그 자리가 돼요
        for i in range(1, 31):
            broadcast(status("TRACKING", other[0], other[1], round((steps + i) / 30, 3)))
            if i >= 2:
                path.append([other[0], other[1], round((steps + i) / 30, 3)])
            time.sleep(1 / 30)
        tx, ty = other
    broadcast(status("FINISHED"))
    distance = (dx ** 2 + dy ** 2) ** 0.5
    broadcast({"cmd": "RESULT", "reason": reason, "hole": hole, "ts": now_ms(),
               "start": [sx, sy], "stop": [round(tx, 1), round(ty, 1)] if reason != "LOST" else None,
               "distance_mm": round(distance, 1), "duration": steps / 30, "avg_speed": None,
               "max_speed": None, "straightness": 1.0, "launch_speed": 1500.0, "launch_angle": 0.0,
               "fields": ["x", "y", "t"], "points": [[sx, sy, 0.0]] + path})


def is_number(text: str) -> bool:
    try:
        float(text)
        return True
    except ValueError:
        return False


HELP = """  b1 ~ b15 : 그 공 위에 멈춤 (이미 들어간 공은 "없는 공")
  break    : 랙 영역(1번 공 앞쪽)에 멈춤 → 공이 흩어져요
  miss     : 당구대 안 빈 곳에 멈춤
  out      : 당구대 밖(매트 안)에 멈춤
  lost     : 매트 밖으로 나감 (LOST)
  hole     : 홀컵에 빠짐 (HOLE_IN)
  x y      : mm 좌표 그대로 (예: 2000 900)
  cancel   : 퍼팅 취소
  q        : 끝"""


def main() -> None:
    server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    server.bind((HOST, PORT))
    server.listen()
    threading.Thread(target=accept_loop, args=(server,), daemon=True).start()
    print(f"가짜 golf_traker 엔진: {HOST}:{PORT} 에서 기다려요. Godot 게임을 켜세요. (q = 끝)")
    print(HELP)
    while True:
        try:
            line = input("명령 (도움말 = h) > ").strip()
        except (EOFError, KeyboardInterrupt):
            break
        parts = line.split()
        try:
            if line in ("q", "quit", "exit"):
                break
            elif line in ("h", "help", "?"):
                print(HELP)
                continue
            elif line == "hole":
                h = HOLES[0]
                putt((h["x_mm"], h["y_mm"]), "HOLE_IN", h["id"])
            elif line == "lost":
                putt(None, "LOST")
            elif line == "cancel":
                putt(None, "CANCEL")
            elif len(parts) == 3 and parts[0] == "mm":
                putt((float(parts[1]), float(parts[2])))
            elif len(parts) == 2 and all(is_number(x) for x in parts):
                putt((float(parts[0]), float(parts[1])))
            elif line.split()[0] in ("break", "miss", "out") or (line[0] == "b" and line[1:].isdigit()):
                data = load_balls()
                if data is None:
                    print("  공 자리 파일(mock_balls.json)이 없어요. 게임(Godot ▶)을 먼저 켜 주세요")
                    continue
                spot, note = spot_for(line.split()[0], data)
                if spot is None:
                    print("  " + note)
                    continue
                putt(spot)
            elif line:
                print("  모르는 명령이에요. h 를 눌러 보세요")
                continue
            else:
                continue
            print("  보냈어요")
        except (ValueError, IndexError):
            print("  숫자로 써 주세요")
    server.close()


if __name__ == "__main__":
    main()

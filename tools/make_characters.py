"""바다 친구 8마리 그림 만들기: SVG → 512x512 투명 PNG → 미리보기 한 장.

실행: python tools/make_characters.py
결과: assets/characters/<id>.png, <id>_happy.png, <id>_sad.png, preview.png
      원본 SVG 는 assets/characters/src/
주의: 다시 실행하면 같은 이름의 PNG 를 덮어써요. 직접 그린 그림을 넣었다면 먼저 옮겨 두세요.
"""
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).parent))
from run_tests import find_godot  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "characters"
SRC = OUT / "src"

LINE = "#2b2140"   # 모두 같은 굵은 외곽선
W = 12
FACES = ["", "_happy", "_sad"]


def circle(x, y, r, fill, stroke=LINE, width=W, extra=""):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{width}" {extra}/>'


def dot(x, y, r, fill, opacity=1.0):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" fill-opacity="{opacity}"/>'


def oval(x, y, rx, ry, fill, angle=0, stroke=LINE, width=W):
    return (f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}" stroke="{stroke}" '
            f'stroke-width="{width}" transform="rotate({angle} {x} {y})"/>')


def path(d, fill="none", stroke=LINE, width=W):
    return (f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{width}" '
            'stroke-linecap="round" stroke-linejoin="round"/>')


def tube(d, color, width):
    """외곽선이 있는 굵은 선 (다리, 꼬리, 촉수)"""
    return path(d, stroke=LINE, width=width + W * 2) + path(d, stroke=color, width=width)


def both(make):
    """왼쪽(-1)과 오른쪽(1)을 같이"""
    return make(-1) + make(1)


# 손(지느러미) 자리: (몸 가운데에서 옆으로, 위에서부터, 기울기)
HANDS = {"": (166, 328, 30), "_happy": (182, 172, 45), "_sad": (132, 170, 48)}


def hands(face, color, rx=34, ry=54):
    dx, y, angle = HANDS[face]
    return both(lambda s: oval(256 + s * dx, y, rx, ry, color, s * angle if face == "_happy" else -s * angle))


def claws(face, color):
    dx, y = {"": (188, 236), "_happy": (174, 166), "_sad": (146, 184)}[face]

    def claw(s):
        x = 256 + s * dx
        arm = tube(f"M {256 + s * 130} 300 Q {256 + s * 205} {(300 + y) / 2 + 20} {x} {y}", color, 26)
        pincer = path(f"M {x} {y} L {x + s * 6} {y - 56} A 56 56 0 1 {1 if s < 0 else 0} {x - s * 40} {y - 40} Z",
                      fill=color)
        return arm + pincer
    return both(claw)


def eyes(face):
    out = ""
    for s in (-1, 1):
        x, y = 256 + s * 62, 238
        if face == "_happy":   # ^ ^
            out += path(f"M {x - 34} {y + 12} Q {x} {y - 40} {x + 34} {y + 12}", width=17)
        else:
            out += circle(x, y, 40, "#ffffff", width=9)
            py = y + (10 if face == "_sad" else 3)
            out += dot(x - s * 3, py, 27, LINE)
            out += dot(x - s * 3 + 10, py - 11, 10, "#ffffff")
            out += dot(x - s * 3 - 9, py + 10, 5, "#ffffff")
            if face == "_sad":  # 축 처진 눈썹
                out += path(f"M {x - s * 36} {y - 66} L {x + s * 34} {y - 46}", width=13)
    if face == "_sad":          # 눈물
        out += path("M 340 270 Q 368 312 344 322 Q 318 314 340 270 Z", fill="#8fdcff", width=7)
    return out


def blush():
    return both(lambda s: dot(256 + s * 112, 300, 26, "#ff6f8d", 0.55))


def mouth(face, y=318):
    if face == "_happy":
        return (path(f"M 216 {y - 8} Q 256 {y - 2} 296 {y - 8} Q 290 {y + 52} 256 {y + 52} "
                     f"Q 222 {y + 52} 216 {y - 8} Z", fill="#8a2846", width=9)
                + oval(256, y + 36, 22, 12, "#ff7d93", stroke="none", width=0))
    if face == "_sad":
        return path(f"M 224 {y + 26} Q 256 {y - 6} 288 {y + 26}", width=12)
    return path(f"M 224 {y} Q 256 {y + 34} 288 {y}", width=12)


def sparkle(x, y, r):
    return path(f"M {x} {y - r} Q {x + 4} {y - 4} {x + r} {y} Q {x + 4} {y + 4} {x} {y + r} "
                f"Q {x - 4} {y + 4} {x - r} {y} Q {x - 4} {y - 4} {x} {y - r} Z", fill="#ffe14d", width=6)


def body(fill):
    return circle(256, 276, 165, fill)


# ---- 8마리 ----------------------------------------------------------------

def penguin(face):
    c, shade = "#343a55", "#4a5275"
    feet = both(lambda s: oval(256 + s * 68, 440, 50, 26, "#ffa526"))
    patch = (path("M 256 178 C 210 130 118 160 122 255 C 124 370 180 425 256 425 "
                  "C 332 425 388 370 390 255 C 394 160 302 130 256 178 Z", fill="#ffffff", width=9))
    tuft = path("M 256 112 Q 250 68 292 58 M 250 112 Q 232 82 208 84", width=13)
    if face == "_happy":
        beak = (path("M 222 290 L 290 290 L 256 318 Z", fill="#ffa526", width=9)
                + path("M 230 328 L 282 328 L 256 368 Z", fill="#ff8a1f", width=9))
    elif face == "_sad":
        beak = path("M 214 332 Q 256 286 298 332 Q 256 318 214 332 Z", fill="#ffa526", width=9)
    else:
        beak = path("M 220 296 Q 256 282 292 296 L 256 338 Z", fill="#ffa526", width=9)
    return tuft + feet + body(c) + patch + eyes(face) + blush() + beak + hands(face, shade, 30, 62)


def seal(face):
    c, light = "#d9c3ac", "#fbf1e6"
    tail = both(lambda s: oval(256 + s * 58, 438, 56, 28, "#c4a88d", s * 18))
    spots = dot(214, 142, 13, "#b39478") + dot(256, 130, 17, "#b39478") + dot(300, 146, 11, "#b39478")
    muzzle = both(lambda s: circle(256 + s * 34, 320, 44, light, width=8)) + dot(256, 322, 34, light)
    nose = oval(256, 292, 24, 17, LINE)
    whiskers = both(lambda s: path(
        f"M {256 + s * 74} 310 L {256 + s * 150} 296 M {256 + s * 76} 332 L {256 + s * 152} 338", width=7))
    lips = mouth(face, 338) if face == "_happy" else (
        path("M 232 362 Q 256 340 280 362", width=10) if face == "_sad"
        else path("M 256 310 L 256 340 M 230 340 Q 244 362 256 340 Q 268 362 282 340", width=9))
    return tail + body(c) + spots + eyes(face) + blush() + muzzle + lips + nose + whiskers + hands(face, "#c4a88d")


def turtle(face):
    green, dark = "#7fd65a", "#62b944"
    shell = circle(256, 290, 198, "#b9762f") + circle(256, 290, 172, "#d99a48", width=8)
    plates = "".join(path(d, stroke="#8a541c", width=9) for d in [
        "M 98 222 L 142 250", "M 414 222 L 370 250", "M 80 330 L 128 326", "M 432 330 L 384 326",
        "M 256 96 L 256 130", "M 160 130 L 186 164", "M 352 130 L 326 164"])
    feet = both(lambda s: oval(256 + s * 108, 448, 52, 34, dark, s * 14))
    head = circle(256, 272, 150, green)
    freckles = dot(228, 158, 10, dark) + dot(262, 148, 14, dark) + dot(294, 162, 9, dark)
    return shell + plates + feet + head + freckles + eyes(face) + blush() + mouth(face) + hands(face, dark)


def octopus(face):
    c, shade = "#ff7fb6", "#f0659f"
    legs = "".join(tube(d, c, 40) for d in [
        "M 150 370 Q 130 430 82 428", "M 208 390 Q 204 452 168 462", "M 256 400 Q 262 450 282 466",
        "M 304 390 Q 312 448 348 458", "M 362 370 Q 384 428 430 424"])
    suckers = "".join(dot(x, y, 9, "#ffd0e4") for x, y in [(104, 427), (180, 455), (274, 458), (336, 452), (408, 424)])
    ends = {"": [(-1, "M 120 300 Q 62 320 60 372"), (1, "M 392 300 Q 450 320 452 372")],
            "_happy": [(-1, "M 124 270 Q 52 250 62 156"), (1, "M 388 270 Q 460 250 450 156")],
            "_sad": [(-1, "M 120 290 Q 44 200 150 140"), (1, "M 392 290 Q 468 200 362 140")]}
    arms = "".join(tube(d, shade, 40) for _, d in ends[face])
    dome = path("M 92 290 C 92 60 420 60 420 290 C 420 380 340 418 256 418 C 172 418 92 380 92 290 Z", fill=c)
    shine = oval(168, 160, 30, 18, "#ffb8d7", -35, stroke="none", width=0)
    return legs + suckers + dome + shine + eyes(face) + blush() + mouth(face) + arms


def dolphin(face):
    c, shade = "#45c4f5", "#279fd6"
    fin = path("M 230 122 C 250 60 310 34 356 40 C 328 70 326 110 346 150 Z", fill=shade)
    tail = path("M 366 392 C 420 400 452 380 470 346 C 488 392 476 424 446 436 C 470 448 478 468 472 488 "
                "C 428 484 390 460 350 432 Z", fill=shade)
    belly = path("M 128 318 C 160 276 208 298 256 298 C 304 298 352 276 384 318 C 372 398 320 432 256 432 "
                 "C 192 432 140 398 128 318 Z", fill="#eefaff", width=8)
    snout = path("M 190 312 C 190 276 322 276 322 312 C 322 356 292 394 256 394 C 220 394 190 356 190 312 Z",
                 fill="#bfeaff") + dot(238, 298, 6, LINE) + dot(274, 298, 6, LINE)
    if face == "_happy":
        lips = path("M 212 326 Q 256 342 300 326 Q 292 376 256 376 Q 220 376 212 326 Z", fill="#8a2846", width=9)
    elif face == "_sad":
        lips = path("M 224 356 Q 256 330 288 356", width=10)
    else:
        lips = path("M 214 332 Q 256 364 298 332", width=10)
    return fin + tail + body(c) + belly + eyes(face) + blush() + snout + lips + hands(face, shade, 32, 60)


def crab(face):
    c, dark = "#f4483a", "#d32f2a"
    legs = "".join(both(lambda s, i=i: tube(
        f"M {256 + s * 130} {340 + i * 30} Q {256 + s * 200} {350 + i * 34} {256 + s * (206 - i * 22)} {420 + i * 24}",
        dark, 22)) for i in range(3))
    stalks = both(lambda s: tube(f"M {256 + s * 46} 160 L {256 + s * 66} 90", c, 16) + circle(256 + s * 68, 80, 22, c))
    shell = oval(256, 290, 182, 146, c)
    spots = dot(206, 178, 12, "#ff8a6e") + dot(256, 168, 16, "#ff8a6e") + dot(306, 180, 10, "#ff8a6e")
    return stalks + legs + shell + spots + eyes(face) + blush() + mouth(face) + claws(face, c)


def seahorse(face):
    c, shade = "#ffc51f", "#ff9a1a"
    crest = "".join(circle(x, y, r, shade) for x, y, r in [
        (256, 104, 40), (326, 118, 36), (382, 164, 34), (414, 228, 30), (420, 292, 24)])
    tail = tube("M 292 420 C 310 490 210 500 196 456 C 188 424 228 414 244 436", c, 40)
    belly = "".join(path(f"M {204 + i * 6} {374 + i * 24} Q 256 {388 + i * 24} {308 - i * 6} {374 + i * 24}",
                         stroke="#e08a00", width=9) for i in range(3))
    snout = oval(256, 324, 46, 50, "#ffdd6b")
    if face == "_happy":
        lips = path("M 228 332 Q 256 340 284 332 Q 278 366 256 366 Q 234 366 228 332 Z", fill="#8a2846", width=8)
    elif face == "_sad":
        lips = path("M 236 350 Q 256 330 276 350", width=10)
    else:
        lips = path("M 234 336 Q 256 358 278 336", width=10)
    nostrils = dot(240, 304, 6, LINE) + dot(272, 304, 6, LINE)
    return crest + tail + body(c) + belly + eyes(face) + blush() + snout + nostrils + lips + hands(face, shade, 28, 46)


def whale(face):
    c, shade = "#8a6cf0", "#6d4fd6"
    water = "#8fe0ff"
    if face == "_happy":
        spout = tube("M 256 120 Q 250 50 188 52", water, 18) + tube("M 256 120 Q 262 50 324 52", water, 18) \
            + tube("M 256 120 L 256 34", water, 18)
    elif face == "_sad":
        spout = tube("M 256 120 Q 258 76 300 86 Q 316 92 312 112", water, 16)
    else:
        spout = tube("M 256 120 Q 250 72 206 78", water, 18) + tube("M 256 120 Q 262 72 306 78", water, 18)
    tail = path("M 380 380 C 430 380 456 350 462 310 C 492 344 496 386 468 408 C 494 414 506 434 504 456 "
                "C 456 466 404 446 362 420 Z", fill=shade)
    belly = path("M 104 330 C 160 296 352 296 408 330 C 388 404 328 440 256 440 C 184 440 124 404 104 330 Z",
                 fill="#e9e3ff", width=8)
    grooves = "".join(path(f"M {x} 392 Q {x + d} 414 {x + d} 434", stroke="#b3a4ec", width=8)
                      for x, d in [(196, 6), (232, 3), (280, -3), (316, -6)])
    return spout + tail + body(c) + belly + grooves + eyes(face) + blush() + mouth(face) + hands(face, shade, 32, 58)


ANIMALS = {"penguin": (penguin, "펭귄"), "seal": (seal, "물개"), "turtle": (turtle, "거북이"),
           "octopus": (octopus, "문어"), "dolphin": (dolphin, "돌고래"), "crab": (crab, "꽃게"),
           "seahorse": (seahorse, "해마"), "whale": (whale, "아기고래")}


def svg(name, face):
    art = ANIMALS[name][0](face)
    if face == "_happy":
        art += sparkle(62, 80, 30) + sparkle(452, 108, 24)
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">'
            f"{art}</svg>\n")


def preview():
    cell, label = 300, 60
    sheet = Image.new("RGB", (cell * 8, (cell + label) * 3), "#1b1a35")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype("C:/Windows/Fonts/malgunbd.ttf", 30)
    for row, (face, mood) in enumerate(zip(FACES, ["보통", "기쁨", "아쉬움"])):
        for col, name in enumerate(ANIMALS):
            art = Image.open(OUT / f"{name}{face}.png").convert("RGBA").resize((cell - 20, cell - 20), Image.LANCZOS)
            x, y = col * cell, row * (cell + label)
            sheet.paste(art, (x + 10, y + 10), art)
            draw.text((x + cell / 2, y + cell + 20), f"{ANIMALS[name][1]} · {mood}", font=font,
                      fill="white", anchor="mm")
    sheet.save(OUT / "preview.png")


def main():
    SRC.mkdir(parents=True, exist_ok=True)
    (SRC / ".gdignore").touch()  # 원본 SVG 는 Godot 이 가져오지 않게
    for name in ANIMALS:
        for face in FACES:
            (SRC / f"{name}{face}.svg").write_text(svg(name, face), encoding="utf-8")
    subprocess.run([find_godot(), "--headless", "--path", str(ROOT), "-s",
                    str(ROOT / "tools" / "svg_to_png.gd")], check=True)
    preview()
    print("만들었어요:", OUT)


if __name__ == "__main__":
    main()

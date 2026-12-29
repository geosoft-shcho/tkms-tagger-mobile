"""Fluent에 없는 앱 아이콘을 담은 assets/fonts/AppIcons.ttf를 만든다.

사용법 (작업 트리 밖 임시 가상환경):
  python3 -m venv /tmp/appicons-venv
  /tmp/appicons-venv/bin/pip install fonttools
  /tmp/appicons-venv/bin/python scripts/build_app_icons.py

글리프는 와이어프레임 SVG의 24 단위 좌표를 그대로 옮긴다(1단위 = 100).
"""

import math
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

UNIT = 100
EM = 24 * UNIT
SEGMENT_COUNT = 8
OUTPUT = Path(__file__).resolve().parent.parent / 'assets/fonts/AppIcons.ttf'


def draw_circle(pen, cx, cy, r, is_clockwise):
    """원을 2차 곡선 8조각으로 그린다. 바깥 윤곽은 시계 방향, 구멍은 반시계 방향이다."""
    step = (-1 if is_clockwise else 1) * 2 * math.pi / SEGMENT_COUNT
    control_r = r / math.cos(step / 2)

    def point(angle, radius):
        return (round((cx + radius * math.cos(angle)) * UNIT), round((cy + radius * math.sin(angle)) * UNIT))

    pen.moveTo(point(0, r))
    for i in range(SEGMENT_COUNT):
        pen.qCurveTo(point((i + 0.5) * step, control_r), point((i + 1) * step, r))
    pen.closePath()


def build_record():
    """링(반지름 8, 선 굵기 2) 안의 채운 점(반지름 3.5)"""
    pen = TTGlyphPen(None)
    draw_circle(pen, 12, 12, 9, is_clockwise=True)
    draw_circle(pen, 12, 12, 7, is_clockwise=False)
    draw_circle(pen, 12, 12, 3.5, is_clockwise=True)
    return pen.glyph()


def build_stop():
    """같은 링 안의 채운 사각형(한 변 6). TrueType 윤곽은 바깥이 시계 방향이다."""
    pen = TTGlyphPen(None)
    draw_circle(pen, 12, 12, 9, is_clockwise=True)
    draw_circle(pen, 12, 12, 7, is_clockwise=False)
    pen.moveTo((9 * UNIT, 9 * UNIT))
    for x, y in ((9, 15), (15, 15), (15, 9)):
        pen.lineTo((x * UNIT, y * UNIT))
    pen.closePath()
    return pen.glyph()


def main():
    glyphs = {'.notdef': TTGlyphPen(None).glyph(), 'record': build_record(), 'stop': build_stop()}
    builder = FontBuilder(EM, isTTF=True)
    builder.setupGlyphOrder(list(glyphs))
    builder.setupCharacterMap({0xE000: 'record', 0xE001: 'stop'})
    builder.setupGlyf(glyphs)
    builder.setupHorizontalMetrics({'.notdef': (EM, 0), 'record': (EM, 3 * UNIT), 'stop': (EM, 3 * UNIT)})
    builder.setupHorizontalHeader(ascent=EM, descent=0)
    builder.setupNameTable({'familyName': 'AppIcons', 'styleName': 'Regular'})
    builder.setupOS2(sTypoAscender=EM, sTypoDescender=0, usWinAscent=EM, usWinDescent=0)
    builder.setupPost()
    builder.save(OUTPUT)
    print(f'wrote {OUTPUT}')


if __name__ == '__main__':
    main()

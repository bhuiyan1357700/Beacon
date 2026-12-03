"""アプリのアイコンを作る（Beacon Mono：黒い地に、赤い点と白い電波）。

使い方：python tools/make_app_icon.py
出てくるファイル：
  assets/icon/icon.png             … iOS・古い Android 用（黒い地つき、1024×1024）
  assets/icon/icon_foreground.png  … Android の「形が変わるアイコン」の前の絵（すき通し）
そのあと：dart run flutter_launcher_icons
"""

from PIL import Image, ImageDraw

INK = (17, 17, 17, 255)
WHITE = (243, 243, 243, 255)
RED = (226, 52, 58, 255)

SIZE = 1024
SS = 4  # 4倍の大きさで描いてから縮めて、ふちをなめらかにする


def draw_mark(draw, size, scale):
    """真ん中の赤い点と、左右に2本ずつの電波。scale は絵全体の大きさ（1 = 画面いっぱい）"""
    c = size / 2
    u = size * scale / 1024  # 1024 のときの 1px

    def arc(radius, width):
        box = [c - radius * u, c - radius * u, c + radius * u, c + radius * u]
        for start, end in ((-48, 48), (132, 228)):
            draw.arc(box, start, end, fill=WHITE, width=round(width * u))

    dot = 92 * u
    draw.ellipse([c - dot, c - dot, c + dot, c + dot], fill=RED)
    arc(250, 58)
    arc(400, 58)


def render(scale, background):
    big = SIZE * SS
    img = Image.new('RGBA', (big, big), INK if background else (0, 0, 0, 0))
    draw_mark(ImageDraw.Draw(img), big, scale)
    return img.resize((SIZE, SIZE), Image.LANCZOS)


if __name__ == '__main__':
    import os

    os.makedirs('assets/icon', exist_ok=True)
    # iOS・古い Android：角は端末が丸くするので、四角いまま
    render(0.82, background=True).save('assets/icon/icon.png')
    # Android の前の絵：丸や角丸に切られても欠けないよう、見える範囲（真ん中の約61%）に収める
    render(0.70, background=False).save('assets/icon/icon_foreground.png')

    # Web 版（ホーム画面に追加したとき・ブラウザのタブ）
    os.makedirs('web/icons', exist_ok=True)
    full = render(0.82, background=True).convert('RGB')
    # maskable：丸などに切られても欠けないよう、小さめに描く
    maskable = render(0.66, background=True).convert('RGB')
    for size in (192, 512):
        full.resize((size, size), Image.LANCZOS).save(f'web/icons/Icon-{size}.png')
        maskable.resize((size, size), Image.LANCZOS).save(
            f'web/icons/Icon-maskable-{size}.png'
        )
    full.resize((180, 180), Image.LANCZOS).save('web/icons/apple-touch-icon.png')
    full.resize((32, 32), Image.LANCZOS).save('web/favicon.png')
    print('ok')

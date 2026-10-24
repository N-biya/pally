"""Builds every app icon and splash image from the logo (REL-01).

    python tools/make_icons.py [path/to/logo.jpg|png]

Default source: app/assets/brand/pally_logo_source.jpg — the logo on its
flat cream background. Re-run after changing the logo. Needs Pillow only.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / 'app'
RES = APP / 'android' / 'app' / 'src' / 'main' / 'res'
SRC = Path(sys.argv[1]) if len(sys.argv) > 1 else APP / 'assets' / 'brand' / 'pally_logo_source.jpg'

DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
# Background behind the logo in the source image; also the icon and splash
# background so the adaptive icon looks identical to the original artwork.
CREAM = (254, 247, 231)
DARK_PAPER = (23, 17, 14)  # FE §2.1 dark `paper`
BODY = 0  # width of the P in the cut-out logo, set in main()


def cutout(src: Image.Image) -> Image.Image:
    """The logo on transparency: alpha from distance to the cream background,
    with a soft ramp so the anti-aliased edges stay smooth."""
    rgb = src.convert('RGB')
    out = Image.new('RGBA', rgb.size)
    px, po = rgb.load(), out.load()
    lo, hi = 18, 70  # colour distance: <= lo transparent, >= hi opaque
    for y in range(rgb.height):
        for x in range(rgb.width):
            r, g, b = px[x, y]
            d = abs(r - CREAM[0]) + abs(g - CREAM[1]) + abs(b - CREAM[2])
            a = 0 if d <= lo else 255 if d >= hi else int(255 * (d - lo) / (hi - lo))
            po[x, y] = (r, g, b, a)
    return out.crop(out.getbbox())


def body_width(logo: Image.Image) -> int:
    """Width of the main mark (the P), i.e. up to the first clear vertical
    gap of 8+ px; the sparkle lines after it hang off to the right."""
    alpha = logo.getchannel('A')
    filled = [any(alpha.getpixel((x, y)) > 40 for y in range(0, logo.height, 2))
              for x in range(logo.width)]
    x = 0
    while x < logo.width:
        if filled[x]:
            x += 1
            continue
        run = x
        while run < logo.width and not filled[run]:
            run += 1
        if run - x >= 8:
            return x
        x = run
    return logo.width


def fit(logo: Image.Image, canvas: int, share: float, bg=None) -> Image.Image:
    """[logo] scaled so its longer side is [share] of a square [canvas],
    with the P (not the whole mark incl. sparkle) centred horizontally."""
    side = round(canvas * share)
    scale = side / max(logo.size)
    art = logo.resize((max(1, round(logo.width * scale)), max(1, round(logo.height * scale))), Image.LANCZOS)
    img = Image.new('RGBA', (canvas, canvas), bg + (255,) if bg else (0, 0, 0, 0))
    body = round(BODY * scale)
    x = min(canvas // 2 - body // 2, canvas - art.width)  # never crop the sparkle
    img.alpha_composite(art, (x, (canvas - art.height) // 2))
    return img


def monochrome(logo: Image.Image) -> Image.Image:
    """Android 13 themed icon: one colour (white) shape, system tints it."""
    alpha = logo.getchannel('A')
    white = Image.new('RGBA', logo.size, (255, 255, 255, 0))
    white.putalpha(alpha)
    return white


def main() -> None:
    global BODY
    logo = cutout(Image.open(SRC))
    BODY = body_width(logo)
    logo.save(APP / 'assets' / 'brand' / 'pally_logo.png', optimize=True)
    mono = monochrome(logo)

    for name, k in DENSITIES.items():
        d = RES / f'mipmap-{name}'
        d.mkdir(exist_ok=True)
        # Legacy icon (pre-Android 8): rounded cream square with the logo.
        legacy = fit(logo, round(48 * k), 0.62, CREAM)
        mask = Image.new('L', legacy.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, legacy.width - 1, legacy.height - 1), radius=round(10 * k), fill=255)
        legacy.putalpha(mask)
        legacy.save(d / 'ic_launcher.png', optimize=True)
        # Adaptive layers are 108 dp; the logo stays inside the 66 dp safe
        # zone so no launcher mask (circle, squircle) clips it.
        fit(logo, round(108 * k), 0.50).save(d / 'ic_launcher_foreground.png', optimize=True)
        fit(mono, round(108 * k), 0.50).save(d / 'ic_launcher_monochrome.png', optimize=True)
        # Notification small icon: white silhouette, 24 dp.
        dd = RES / f'drawable-{name}'
        dd.mkdir(exist_ok=True)
        fit(mono, round(24 * k), 0.92).save(dd / 'ic_notification.png', optimize=True)
        # Splash logo (pre-Android 12 launch_background): 96 dp.
        fit(logo, round(96 * k), 1.0).save(dd / 'splash_logo.png', optimize=True)
        # Android 12+ splash icon: 288 dp canvas, logo inside the 192 dp circle.
        fit(logo, round(288 * k), 0.42).save(dd / 'splash_icon.png', optimize=True)

    # Play Store icon (512 px, no transparency).
    fit(logo, 512, 0.62, CREAM).convert('RGB').save(APP / 'assets' / 'brand' / 'play_store_icon.png', optimize=True)
    print('icons written from', SRC)


if __name__ == '__main__':
    main()

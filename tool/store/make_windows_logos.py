"""Microsoft Store logo art, one set per listing language:

    python tool/store/make_windows_logos.py

Writes store-screenshots/windows/<lang>/box-art.png (1:1, 2160x2160 -- the app
icon: the black cross on white) and poster-art.png (9:16, 1440x2160 -- the
white cross on the brand surface with the localized name). Uses Windows'
Segoe UI; run from the repository root.
"""
import os
from PIL import Image, ImageDraw, ImageFont

ICON = 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png'
SURFACE = (0x10, 0x10, 0x10)          # kBrandSurface (lib/theme.dart)
FONTS = os.path.join(os.environ.get('WINDIR', r'C:\Windows'), 'Fonts')


def cross_mask(height):
    icon = Image.open(ICON).convert('L')
    mask = icon.point(lambda v: 255 - v)          # the black cross -> opaque
    mask = mask.crop(mask.getbbox())
    return mask.resize((round(mask.width * height / mask.height), height), Image.LANCZOS)


def title(locale):
    with open(f'store-listing/{locale}/title.txt', encoding='utf-8') as f:
        return f.read().strip()


for lang, locale in (('en', 'en-US'), ('ru', 'ru-RU')):
    out = f'store-screenshots/windows/{lang}'
    os.makedirs(out, exist_ok=True)

    # 1:1 box art: the app icon itself, redrawn at full size.
    box = Image.new('RGB', (2160, 2160), (255, 255, 255))
    m = cross_mask(1340)
    box.paste((0, 0, 0), ((2160 - m.width) // 2, (2160 - m.height) // 2), m)
    box.save(f'{out}/box-art.png')

    # 9:16 poster art: white cross on the brand surface, name below.
    poster = Image.new('RGB', (1440, 2160), SURFACE)
    m = cross_mask(980)
    poster.paste((255, 255, 255), ((1440 - m.width) // 2, 430), m)
    d = ImageDraw.Draw(poster)
    t = title(locale)
    for size in range(130, 40, -4):
        font = ImageFont.truetype(os.path.join(FONTS, 'segoeuisl.ttf'), size)
        if d.textlength(t, font=font) <= 1440 - 2 * 110:
            break
    d.text((720, 1640), t, font=font, fill=(255, 255, 255), anchor='mm')
    poster.save(f'{out}/poster-art.png')
    print(out, 'box-art.png poster-art.png')

"""Google Play's feature graphic (1024x500), one per listing language:

    python tool/store/make_feature_graphic.py

Writes store-screenshots/android/<lang>/feature-graphic.png: the app's cross in
white on the brand surface, with the localized name and subtitle from
store-listing/. Uses Windows' Segoe UI; run from the repository root.
"""
import os
from PIL import Image, ImageDraw, ImageFont

W, H = 1024, 500
SURFACE = (0x10, 0x10, 0x10)          # kBrandSurface (lib/theme.dart)
ICON = 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png'
FONTS = os.path.join(os.environ.get('WINDIR', r'C:\Windows'), 'Fonts')


def text(lang, field):
    with open(f'store-listing/{lang}/{field}.txt', encoding='utf-8') as f:
        return f.read().strip()


def cross(height):
    """The icon's black cross as a white-on-transparent image, cropped and scaled."""
    icon = Image.open(ICON).convert('L')
    mask = icon.point(lambda v: 255 - v)          # cross -> opaque
    mask = mask.crop(mask.getbbox())
    w = round(mask.width * height / mask.height)
    mask = mask.resize((w, height), Image.LANCZOS)
    out = Image.new('RGBA', mask.size, (255, 255, 255, 0))
    out.putalpha(mask)
    return out


for lang, locale in (('en', 'en-US'), ('ru', 'ru-RU')):
    img = Image.new('RGB', (W, H), SURFACE)
    c = cross(300)
    d = ImageDraw.Draw(img)
    gap, margin = 70, 70
    t, s = text(locale, 'title'), text(locale, 'subtitle')
    # The largest title that fits beside the cross; the group is then centred.
    for size in range(72, 30, -2):
        title = ImageFont.truetype(os.path.join(FONTS, 'segoeuisl.ttf'), size)
        sub = ImageFont.truetype(os.path.join(FONTS, 'segoeui.ttf'), round(size * 0.47))
        text_w = max(d.textlength(t, font=title), d.textlength(s, font=sub))
        if c.width + gap + text_w <= W - 2 * margin:
            break
    x0 = int(W - (c.width + gap + text_w)) // 2
    img.paste(c, (x0, (H - c.height) // 2), c)
    x = x0 + c.width + gap
    d.text((x, H // 2 - 10), t, font=title, fill=(255, 255, 255), anchor='ls')
    d.text((x, H // 2 + 50), s, font=sub, fill=(190, 190, 190), anchor='ls')
    out = f'store-screenshots/android/{lang}'
    os.makedirs(out, exist_ok=True)
    img.save(f'{out}/feature-graphic.png')
    print(f'{out}/feature-graphic.png')

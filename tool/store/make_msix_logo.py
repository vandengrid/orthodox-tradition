"""The Windows package logo (MSIX: Start menu, taskbar, Store tiles):

    python tool/store/make_msix_logo.py

Writes windows/runner/resources/msix_logo.png (1024x1024): the iOS master icon with
rounded, transparent corners -- the same design as windows/runner/resources/app_icon.ico
(corner radius 22.3%, fitted to the .ico pixel for pixel), so the title-bar icon and
the packaged app's icons match. pubspec.yaml's msix_config points logo_path here with
trim_logo: false; the msix tool's default trim would cut the white margin away and
leave the cross touching the edges. Run from the repository root.
"""
from PIL import Image, ImageDraw

SRC = 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png'
OUT = 'windows/runner/resources/msix_logo.png'
SIZE, SUPER = 1024, 4
RADIUS = 0.2227  # of the side; matches app_icon.ico

big = SIZE * SUPER
art = Image.open(SRC).convert('RGBA').resize((big, big), Image.LANCZOS)
mask = Image.new('L', (big, big), 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), round(big * RADIUS), fill=255)
art.putalpha(mask)
art.resize((SIZE, SIZE), Image.LANCZOS).save(OUT, optimize=True)
print(OUT)

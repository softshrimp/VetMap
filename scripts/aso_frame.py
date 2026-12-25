#!/usr/bin/env python3
"""ASO 截圖合成：raw 模擬器截圖 → 加暖色背景 + 標語 + 圓角陰影。
用法：python3 aso_frame.py <zh|en> <raw_dir> <out_dir>
raw 檔名須為 01-Map.png / 02-Clinics.png / 03-ClinicDetail.png / 04-Products.png / 05-Profile.png
輸出尺寸 = raw 尺寸（模擬器截圖已符合 App Store 對應裝置要求）。
"""
import sys, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

lang, raw_dir, out_dir = sys.argv[1], sys.argv[2], sys.argv[3]

CAPTIONS = {
    'zh': {
        '01-Map': '全港獸醫一圖睇晒',
        '02-Clinics': '評分・收費・服務一覽',
        '03-ClinicDetail': '一鍵致電　路線導航',
        '05-Profile': '免費登入　解鎖更多',
    },
    'en': {
        '01-Map': 'Every vet on one map',
        '02-Clinics': 'Ratings, fees & services',
        '03-ClinicDetail': 'Tap to call & navigate',
        '05-Profile': 'Sign in to unlock more',
    },
}

CN_FONT = '/System/Library/Fonts/STHeiti Medium.ttc'
EN_FONT = '/System/Library/Fonts/Supplemental/Arial Bold.ttf'
FALLBACK = '/Library/Fonts/Arial Unicode.ttf'

TOP_BG = (251, 238, 218)   # 暖金奶白
BOT_BG = (236, 222, 199)
CAP_COLOR = (58, 44, 28)   # 深啡

def load_font(size):
    path = CN_FONT if lang == 'zh' else EN_FONT
    for p in (path, FALLBACK):
        try:
            return ImageFont.truetype(p, size)
        except Exception:
            continue
    return ImageFont.load_default()

def gradient(w, h):
    img = Image.new('RGB', (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / h
        c = tuple(int(TOP_BG[i] + (BOT_BG[i] - TOP_BG[i]) * t) for i in range(3))
        d.line([(0, y), (w, y)], fill=c)
    return img

def round_corners(im, rad):
    mask = Image.new('L', im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, im.size[0], im.size[1]], radius=rad, fill=255)
    im = im.copy()
    im.putalpha(mask)
    return im

os.makedirs(out_dir, exist_ok=True)
made = 0
for sid, cap in CAPTIONS[lang].items():
    raw_path = os.path.join(raw_dir, sid + '.png')
    if not os.path.exists(raw_path):
        print('skip (no raw):', sid)
        continue
    shot = Image.open(raw_path).convert('RGBA')
    W, H = shot.size
    canvas = gradient(W, H).convert('RGBA')
    d = ImageDraw.Draw(canvas)

    # 標語（過闊就縮細）
    fsize = int(W * 0.072)
    f = load_font(fsize)
    while d.textlength(cap, font=f) > W * 0.88 and fsize > 24:
        fsize -= 4
        f = load_font(fsize)
    tw = d.textlength(cap, font=f)
    d.text(((W - tw) / 2, H * 0.072), cap, font=f, fill=CAP_COLOR)

    # 截圖縮放 + 圓角 + 陰影
    target_w = int(W * 0.86)
    target_h = int(H * target_w / W)
    shot2 = round_corners(shot.resize((target_w, target_h), Image.LANCZOS), int(target_w * 0.045))
    px = (W - target_w) // 2
    py = int(H * 0.205)

    shadow = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    blk = round_corners(Image.new('RGBA', shot2.size, (40, 30, 15, 110)), int(target_w * 0.045))
    shadow.paste(blk, (px, py + 16), blk)
    shadow = shadow.filter(ImageFilter.GaussianBlur(26))
    canvas = Image.alpha_composite(canvas, shadow)
    canvas.paste(shot2, (px, py), shot2)

    canvas.convert('RGB').save(os.path.join(out_dir, sid + '.png'))
    made += 1
    print('made', sid, '@', f'{W}x{H}')

print(f'TOTAL {made} screenshots -> {out_dir}')

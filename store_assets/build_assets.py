"""Build LUMA store artwork from the existing app mark and captured Android UI.

Run from the repository root: python store_assets/build_assets.py
Requires Pillow and vtracer. This script never invents application UI.
"""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps
import json
import shutil
import re
from html import escape
import vtracer

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "store_assets"
INK = "#111210"
CREAM = "#F4F1EA"
SURFACE = "#FBFAF6"
LIME = "#C6F432"
MUTED = "#6E6C64"
FONT_PATH = ROOT / "assets" / "InstrumentSans[wght].ttf"
MARK = ROOT / "assets" / "logo-mark.png"

SCREENS = [
    ("01-today", "Grow Deeper in Your Faith", "Your personal companion for Scripture, sermons and daily spiritual growth.", "artifacts/qa-2026-12-01/01-today.png", 0),
    ("02-sermon-companion", "Carry Sunday Into Every Day", "Turn your sermon notes into meaningful reflections and daily devotionals.", "artifacts/qa-2026-11-30/10-recap-correct-fields.png", 0),
    ("03-capture-notes", "Capture What Inspires You", "Write your notes, photograph handwritten pages or upload sermon recordings.", "artifacts/qa-2026-11-30/12-new-companion.png", 0),
    ("04-devotionals", "Make Faith a Daily Practice", "Explore personalized 5-day and 7-day devotional journeys.", "artifacts/qa-2026-11-30/06-five-day-one.png", 0),
    ("05-bible-study", "Understand Scripture More Deeply", "Explore Bible passages and discover meaningful insights.", "artifacts/qa-2026-11-29/52-bible-study.png", 0),
    ("06-reading-plans", "Build a Daily Scripture Habit", "Follow guided reading plans, including the Bible in 30 Days.", "artifacts/qa-2026-11-29/140-final-plans-entry.png", 0),
    ("07-scripture-memory", "Keep Scripture Close to Your Heart", "Practice meaningful verses with interactive memory cards.", "artifacts/qa-2026-12-01/13-final-memory-progress.png", 400),
    ("08-reflection", "Reflect. Pray. Grow.", "Create a personal space for prayer, journaling and spiritual growth.", "artifacts/qa-2026-11-29/129-reflect-lower.png", 0),
]


def mkdirs():
    for name in ["branding/source", "branding/logos", "branding/icons", "branding/splash",
                 "google_play/app_icon", "google_play/feature_graphic", "google_play/screenshots",
                 "apple_app_store/app_icon", "apple_app_store/iphone_6_9", "apple_app_store/iphone_6_5",
                 "apple_app_store/ipad_13", "raw_screenshots/android", "raw_screenshots/ios",
                 "editable_templates", "store_listing"]:
        (OUT / name).mkdir(parents=True, exist_ok=True)


def font(size):
    return ImageFont.truetype(str(FONT_PATH), size)


def fit_text(draw, text, max_width, initial, minimum):
    for size in range(initial, minimum - 1, -1):
        f = font(size)
        if draw.textbbox((0, 0), text, font=f)[2] <= max_width:
            return f
    return font(minimum)


def lines(draw, text, max_width, f):
    result, current = [], ""
    for word in text.split():
        trial = f"{current} {word}".strip()
        if draw.textbbox((0, 0), trial, font=f)[2] > max_width and current:
            result.append(current)
            current = word
        else:
            current = trial
    result.append(current)
    return result


def save_rgb(image, path):
    image.convert("RGB").save(path, format="PNG", optimize=True)


def brand():
    raw = Image.open(MARK).convert("RGBA")
    shutil.copy2(MARK, OUT / "branding/source/approved-book-cross-original.png")
    # Trace the established raster mark into editable SVG paths.
    vtracer.convert_file(str(MARK), str(OUT / "branding/source/approved-book-cross-traced.svg"))
    shutil.copy2(ROOT / "luma_dev/assets/luma-logo-mark.svg", OUT / "branding/source/alternate-l-mark-review-only.svg")
    for size, path in [(512, "branding/logos/logo-transparent-512.png"),
                       (256, "branding/logos/logo-transparent-256.png")]:
        raw.resize((size, size), Image.Resampling.LANCZOS).save(OUT / path)
    for name, bg, color in [("light", CREAM, INK), ("dark", INK, SURFACE)]:
        canvas = Image.new("RGB", (1200, 420), bg)
        symbol = raw.resize((290, 290), Image.Resampling.LANCZOS)
        if name == "dark":
            pixels = symbol.load()
            for y in range(symbol.height):
                for x in range(symbol.width):
                    r, g, b, a = pixels[x, y]
                    if a and max(r, g, b) < 110:
                        pixels[x, y] = (251, 250, 246, a)
        canvas.paste(symbol, (76, 65), symbol)
        d = ImageDraw.Draw(canvas)
        d.text((398, 117), "LUMA", font=font(160), fill=color, stroke_width=0)
        canvas.save(OUT / f"branding/logos/luma-logo-{name}.png")
    # A small vector wordmark remains independently editable from the traced icon.
    traced = (OUT / "branding/source/approved-book-cross-traced.svg").read_text(encoding="utf-8")
    paths = "\n".join(re.findall(r"<path [^>]+/>", traced))
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="420" viewBox="0 0 1200 420">
<rect width="1200" height="420" fill="#F4F1EA"/>
<g transform="translate(75 65) scale(.5664)">{paths}</g>
<text x="400" y="270" fill="#111210" font-family="Instrument Sans,Arial,sans-serif" font-size="160" font-weight="700" letter-spacing="2">LUMA</text>
</svg>'''
    (OUT / "branding/source/wordmark-layout.svg").write_text(svg, encoding="utf-8")
    for size, target in [(1024, "branding/icons/master-icon-1024.png"),
                         (1024, "apple_app_store/app_icon/luma-app-store-1024.png"),
                         (512, "google_play/app_icon/luma-play-store-512.png"),
                         (192, "branding/icons/icon-192.png"),
                         (64, "branding/icons/favicon-64.png"),
                         (32, "branding/icons/favicon-32.png")]:
        icon = Image.new("RGB", (size, size), LIME)
        mark_size = round(size * .74)
        mark = raw.resize((mark_size, mark_size), Image.Resampling.LANCZOS)
        icon.paste(mark, ((size - mark_size) // 2, (size - mark_size) // 2), mark)
        save_rgb(icon, OUT / target)
    # Adaptive foreground uses the approved icon with transparent safe padding.
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    sm = raw.resize((260, 260), Image.Resampling.LANCZOS)
    fg.paste(sm, (86, 86), sm)
    fg.save(OUT / "branding/icons/android-adaptive-foreground-432.png")
    Image.new("RGB", (432, 432), LIME).save(OUT / "branding/icons/android-adaptive-background-432.png")
    alpha = raw.getchannel("A").resize((260, 260), Image.Resampling.LANCZOS)
    mono = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    white = Image.new("RGBA", (260, 260), (255, 255, 255, 255))
    white.putalpha(alpha)
    mono.paste(white, (86, 86), white)
    mono.save(OUT / "branding/icons/android-monochrome-432.png")
    splash = Image.new("RGB", (1080, 1920), CREAM)
    mark = raw.resize((360, 360), Image.Resampling.LANCZOS)
    splash.paste(mark, (360, 660), mark)
    ImageDraw.Draw(splash).text((350, 1040), "LUMA", font=font(105), fill=INK)
    splash.save(OUT / "branding/splash/splash-preview-1080x1920.png")


def sanitize_today(im):
    # The source is a genuine Android capture. Replace the personal greeting
    # and QA labels while leaving the app layout and other UI pixels intact.
    d = ImageDraw.Draw(im)
    d.rectangle((20, 67, 610, 155), fill=CREAM)
    d.text((30, 83), "Good morning, Jordan", font=font(46), fill=INK)
    d.rectangle((79, 362, 635, 429), fill=INK)
    d.text((83, 375), "A Practiced Peace", font=font(43), fill=SURFACE)
    d.rectangle((181, 1154, 650, 1228), fill=SURFACE)
    d.text((181, 1163), "A Practiced Peace", font=font(35), fill=INK)
    return im


def screenshots():
    for key, headline, subtitle, rel, crop_y in SCREENS:
        original_path = ROOT / rel
        bundled_path = OUT / f"raw_screenshots/android/{'01-today-sanitized' if key == '01-today' else key}.png"
        source_path = original_path if original_path.exists() else bundled_path
        source = Image.open(source_path).convert("RGB")
        if key == "08-reflection":
            source = source.crop((3, 3, source.width - 3, source.height - 3))
        if key == "01-today":
            if source_path == original_path:
                source = sanitize_today(source)
            source.save(OUT / "raw_screenshots/android/01-today-sanitized.png")
        else:
            if source_path == original_path:
                shutil.copy2(original_path, bundled_path)
        canvas = Image.new("RGB", (1080, 1920), CREAM)
        d = ImageDraw.Draw(canvas)
        d.text((76, 65), "LUMA", font=font(38), fill=INK)
        d.ellipse((979, 74, 997, 92), fill=LIME)
        title_font = font(74)
        title_lines = lines(d, headline, 930, title_font)
        y = 126
        for line in title_lines:
            d.text((76, y), line, font=title_font, fill=INK)
            y += 80
        sub_font = font(31)
        subtitle_lines = lines(d, subtitle, 920, sub_font)
        for line in subtitle_lines:
            d.text((77, y + 4), line, font=sub_font, fill=MUTED)
            y += 44
        top = max(385, y + 35)
        frame = (56, top, 1024, 1870)
        d.rounded_rectangle((49, top + 12, 1031, 1882), radius=43, fill="#DEDAD0")
        width = frame[2] - frame[0]
        height = frame[3] - frame[1]
        resized = source.resize((width, round(source.height * width / source.width)), Image.Resampling.LANCZOS)
        crop_y_px = min(round(crop_y * width / source.width), resized.height - height)
        crop = resized.crop((0, crop_y_px, width, crop_y_px + height))
        mask = Image.new("L", (width, height))
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, width, height), radius=36, fill=255)
        canvas.paste(crop, (frame[0], frame[1]), mask)
        save_rgb(canvas, OUT / f"google_play/screenshots/{key}-1080x1920.png")
        # Editable SVG frame. The referenced source is an actual app capture.
        title_svg = "\n".join(f'<text x="76" y="{126 + i * 80 + 68}" fill="{INK}" font-family="Instrument Sans,Arial,sans-serif" font-size="74" font-weight="700">{escape(line)}</text>' for i, line in enumerate(title_lines))
        subtitle_svg = "\n".join(f'<text x="77" y="{126 + len(title_lines) * 80 + i * 44 + 34}" fill="{MUTED}" font-family="Instrument Sans,Arial,sans-serif" font-size="31">{escape(line)}</text>' for i, line in enumerate(subtitle_lines))
        svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="1920" viewBox="0 0 1080 1920">
<rect width="1080" height="1920" fill="{CREAM}"/>
<defs><clipPath id="app"><rect x="56" y="{top}" width="968" height="{height}" rx="36"/></clipPath></defs>
<text x="76" y="95" fill="{INK}" font-family="Instrument Sans,Arial,sans-serif" font-size="38" font-weight="700">LUMA</text>
{title_svg}
{subtitle_svg}
<image x="56" y="{top - crop_y_px}" width="968" height="{resized.height}" clip-path="url(#app)" href="../raw_screenshots/android/{'01-today-sanitized' if key == '01-today' else key}.png"/>
</svg>'''
        (OUT / f"editable_templates/{key}.svg").write_text(svg, encoding="utf-8")
    sheet = Image.new("RGB", (4 * 300, 2 * 570), "#E8E5DD")
    for i, (key, *_rest) in enumerate(SCREENS):
        preview = Image.open(OUT / f"google_play/screenshots/{key}-1080x1920.png")
        sheet.paste(preview.resize((282, 502), Image.Resampling.LANCZOS), ((i % 4) * 300 + 9, (i // 4) * 570 + 8))
        ImageDraw.Draw(sheet).text(((i % 4) * 300 + 9, (i // 4) * 570 + 520), key, font=font(17), fill=INK)
    sheet.save(OUT / "screenshots-contact-sheet.jpg", quality=90)


def feature_and_previews():
    mark = Image.open(MARK).convert("RGBA")
    feature = Image.new("RGB", (1024, 500), INK)
    d = ImageDraw.Draw(feature)
    symbol = mark.resize((320, 320), Image.Resampling.LANCZOS)
    # Use a light monochrome mark so its shape remains legible on ink.
    white = Image.new("RGBA", symbol.size, SURFACE)
    white.putalpha(symbol.getchannel("A"))
    feature.paste(white, (58, 85), white)
    d.text((425, 105), "LUMA", font=font(75), fill=SURFACE)
    for i, line in enumerate(["Grow Deeper", "in Your Faith"]):
        d.text((425, 208 + i * 80), line, font=font(57), fill=LIME if i == 1 else SURFACE)
    save_rgb(feature, OUT / "google_play/feature_graphic/luma-feature-1024x500.png")
    preview = Image.new("RGB", (900, 370), CREAM)
    icon = Image.open(OUT / "branding/icons/master-icon-1024.png").resize((230, 230), Image.Resampling.LANCZOS)
    preview.paste(icon, (45, 70))
    preview.paste(mark.resize((230, 230), Image.Resampling.LANCZOS), (335, 70), mark.resize((230, 230), Image.Resampling.LANCZOS))
    d = ImageDraw.Draw(preview)
    d.text((49, 315), "Launcher icon", font=font(24), fill=INK)
    d.text((338, 315), "Transparent mark", font=font(24), fill=INK)
    d.text((635, 143), "LUMA", font=font(57), fill=INK)
    preview.save(OUT / "logo-icon-preview.jpg", quality=90)


def apple_templates():
    for folder, size in [("iphone_6_9", (1320, 2868)), ("iphone_6_5", (1242, 2688)), ("ipad_13", (2064, 2752))]:
        for key, headline, subtitle, *_ in SCREENS:
            w, h = size
            measure = ImageDraw.Draw(Image.new("RGB", (1, 1)))
            title_size = round(w * .065)
            sub_size = round(w * .027)
            title_nodes = "\n".join(
                f'<text x="{w*.07:.0f}" y="{h*.07 + i*title_size*1.12:.0f}" fill="{INK}" font-family="Instrument Sans,Arial,sans-serif" font-size="{title_size}" font-weight="700">{escape(line)}</text>'
                for i, line in enumerate(lines(measure, headline, round(w*.86), font(title_size))))
            sub_nodes = "\n".join(
                f'<text x="{w*.07:.0f}" y="{h*.155 + i*sub_size*1.28:.0f}" fill="{MUTED}" font-family="Instrument Sans,Arial,sans-serif" font-size="{sub_size}">{escape(line)}</text>'
                for i, line in enumerate(lines(measure, subtitle, round(w*.86), font(sub_size))))
            svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">
<rect width="{w}" height="{h}" fill="{CREAM}"/>
{title_nodes}
{sub_nodes}
<rect x="{w*.07:.0f}" y="{h*.21:.0f}" width="{w*.86:.0f}" height="{h*.72:.0f}" rx="40" fill="{SURFACE}" stroke="#E2DED3" stroke-width="4"/>
<text x="{w*.15:.0f}" y="{h*.55:.0f}" fill="{MUTED}" font-family="Instrument Sans,Arial,sans-serif" font-size="{w*.035:.0f}">Insert actual iOS capture here</text>
</svg>'''
            (OUT / f"apple_app_store/{folder}/{key}-TEMPLATE.svg").write_text(svg, encoding="utf-8")


if __name__ == "__main__":
    mkdirs()
    brand()
    screenshots()
    feature_and_previews()
    apple_templates()
    print("Generated LUMA branding, eight Android promotional screenshots, and iOS templates.")

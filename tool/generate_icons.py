import os
from PIL import Image, ImageDraw


def draw_round_line(draw: ImageDraw.ImageDraw, p1, p2, color, width: int):
    draw.line([p1, p2], fill=color, width=width)
    r = width / 2.0
    for x, y in (p1, p2):
        draw.ellipse([x - r, y - r, x + r, y + r], fill=color)


def create_logo(size=1024, is_round=False):
    scale = 4
    w = size * scale
    h = size * scale

    bg_mask = Image.new("L", (w, h), 0)
    mask_draw = ImageDraw.Draw(bg_mask)
    margin = int(w * 0.04)
    if is_round:
        mask_draw.ellipse([margin, margin, w - margin, h - margin], fill=255)
    else:
        corner_r = int(w * 0.26)
        mask_draw.rounded_rectangle([margin, margin, w - margin, h - margin], radius=corner_r, fill=255)

    # Subtle diagonal charcoal gradient (#1A1D24 -> #0E1015)
    bg_img = Image.new("RGBA", (w, h), (20, 22, 26, 255))
    bg_draw = ImageDraw.Draw(bg_img)
    for y in range(h):
        t = y / max(1, h - 1)
        r_c = int(28 * (1 - t) + 14 * t)
        g_c = int(31 * (1 - t) + 16 * t)
        b_c = int(38 * (1 - t) + 21 * t)
        bg_draw.line([(0, y), (w, y)], fill=(r_c, g_c, b_c, 255))

    # Subtle 1px-equivalent hairline border inside mask
    border_img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    border_draw = ImageDraw.Draw(border_img)
    bw = max(2, int(w * 0.014))
    if is_round:
        border_draw.ellipse([margin, margin, w - margin, h - margin], outline=(52, 56, 66, 255), width=bw)
    else:
        border_draw.rounded_rectangle(
            [margin, margin, w - margin, h - margin],
            radius=int(w * 0.26),
            outline=(52, 56, 66, 255),
            width=bw,
        )

    composed = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    composed.paste(bg_img, (0, 0), bg_mask)
    composed = Image.alpha_composite(composed, border_img)

    # Draw bespoke geometric "HT" ledger monogram
    icon_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    icon_draw = ImageDraw.Draw(icon_layer)

    stroke_w = max(4, int(w * 0.082))
    alabaster = (250, 249, 246, 255)
    emerald = (52, 211, 153, 255)

    # Left vertical pillar of H
    draw_round_line(icon_draw, (w * 0.28, h * 0.28), (w * 0.28, h * 0.72), alabaster, stroke_w)
    # Center vertical stem (right pillar of H & stem of T)
    draw_round_line(icon_draw, (w * 0.56, h * 0.28), (w * 0.56, h * 0.72), alabaster, stroke_w)
    # Crossbar of H
    draw_round_line(icon_draw, (w * 0.28, h * 0.50), (w * 0.56, h * 0.50), alabaster, stroke_w)
    # Top bar of T in emerald accent
    draw_round_line(icon_draw, (w * 0.44, h * 0.28), (w * 0.74, h * 0.28), emerald, stroke_w)
    # Subtle lower-right balance stroke
    draw_round_line(icon_draw, (w * 0.68, h * 0.54), (w * 0.74, h * 0.72), emerald, stroke_w)

    composed = Image.alpha_composite(composed, icon_layer)
    return composed.resize((size, size), Image.Resampling.LANCZOS)


def main():
    os.makedirs("assets/images", exist_ok=True)

    print("Generating assets/images/app_logo.png...")
    create_logo(512, is_round=False).save("assets/images/app_logo.png", "PNG")
    create_logo(512, is_round=True).save("assets/images/app_logo_circle.png", "PNG")

    buckets = [
        ("mipmap-mdpi", 48),
        ("mipmap-hdpi", 72),
        ("mipmap-xhdpi", 96),
        ("mipmap-xxhdpi", 144),
        ("mipmap-xxxhdpi", 192),
    ]

    for dir_name, px in buckets:
        folder = os.path.join("android/app/src/main/res", dir_name)
        os.makedirs(folder, exist_ok=True)
        create_logo(px, is_round=False).save(os.path.join(folder, "ic_launcher.png"), "PNG")
        create_logo(px, is_round=True).save(os.path.join(folder, "ic_launcher_round.png"), "PNG")
        print(f"Generated {dir_name} ({px}x{px})")

    if os.path.isdir("web/icons"):
        create_logo(192, is_round=False).save("web/icons/Icon-192.png", "PNG")
        create_logo(512, is_round=False).save("web/icons/Icon-512.png", "PNG")
        create_logo(192, is_round=False).save("web/icons/Icon-maskable-192.png", "PNG")
        create_logo(512, is_round=False).save("web/icons/Icon-maskable-512.png", "PNG")
        create_logo(64, is_round=False).save("web/favicon.png", "PNG")
        print("Generated web icons")

    print("All icons successfully generated!")


if __name__ == "__main__":
    main()

import os
import math
from PIL import Image, ImageDraw, ImageFilter

def create_logo(size=1024, is_round=False):
    # High resolution supersampled canvas
    scale = 2
    w = size * scale
    h = size * scale
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    center_x = w / 2
    center_y = h / 2
    radius = (w * 0.44)

    # 1. Background base
    if is_round:
        # Circular mask
        bg_mask = Image.new("L", (w, h), 0)
        mask_draw = ImageDraw.Draw(bg_mask)
        mask_draw.ellipse([center_x - radius, center_y - radius, center_x + radius, center_y + radius], fill=255)
    else:
        # Squircle / rounded rect
        bg_mask = Image.new("L", (w, h), 0)
        mask_draw = ImageDraw.Draw(bg_mask)
        corner_r = int(w * 0.22)
        margin = int(w * 0.05)
        mask_draw.rounded_rectangle([margin, margin, w - margin, h - margin], radius=corner_r, fill=255)

    # Draw gradient background onto a temp surface
    bg_img = Image.new("RGBA", (w, h), (7, 10, 16, 255))
    bg_draw = ImageDraw.Draw(bg_img)

    # Ambient radial glows
    glow_cyan = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow_cyan)
    # Cyan top-left glow
    glow_draw.ellipse([center_x - radius * 1.2, center_y - radius * 1.2, center_x + radius * 0.3, center_y + radius * 0.3], fill=(0, 240, 255, 60))
    # Magenta bottom-right glow
    glow_draw.ellipse([center_x - radius * 0.3, center_y - radius * 0.3, center_x + radius * 1.2, center_y + radius * 1.2], fill=(255, 92, 168, 50))
    # Emerald bottom-center glow
    glow_draw.ellipse([center_x - radius * 0.6, center_y, center_x + radius * 0.6, center_y + radius * 1.1], fill=(25, 245, 139, 45))
    glow_cyan = glow_cyan.filter(ImageFilter.GaussianBlur(int(w * 0.12)))
    bg_img = Image.alpha_composite(bg_img, glow_cyan)

    # Cyber outer ring
    ring_img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ring_draw = ImageDraw.Draw(ring_img)
    ring_r = radius * 0.94
    if is_round:
        ring_draw.ellipse([center_x - ring_r, center_y - ring_r, center_x + ring_r, center_y + ring_r], outline=(0, 240, 255, 80), width=int(w * 0.015))
    else:
        corner_r2 = int(w * 0.18)
        m2 = int(w * 0.08)
        ring_draw.rounded_rectangle([m2, m2, w - m2, h - m2], radius=corner_r2, outline=(0, 240, 255, 80), width=int(w * 0.015))

    # Composite background with mask
    bg_final = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bg_final.paste(bg_img, (0, 0), bg_mask)
    bg_final.paste(ring_img, (0, 0), bg_mask)

    # 2. Draw Central Insignia: Interconnected Hexagonal Trinity "U" + "H"
    icon_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    icon_draw = ImageDraw.Draw(icon_layer)

    # Geometry coordinates
    mid_y = center_y + w * 0.02
    stem_w = int(w * 0.085)
    left_x = center_x - w * 0.22
    right_x = center_x + w * 0.22
    top_y = mid_y - w * 0.26
    bot_y = mid_y + w * 0.16
    corner_curve = int(w * 0.09)

    # Left U-stem (Hisaab - Electric Cyan)
    # Cyan gradient line / path
    icon_draw.line([(left_x, top_y), (left_x, bot_y)], fill=(0, 240, 255, 255), width=stem_w)
    icon_draw.ellipse([left_x - stem_w/2, top_y - stem_w/2, left_x + stem_w/2, top_y + stem_w/2], fill=(0, 240, 255, 255))

    # Right U-stem (Party - Neon Pink/Magenta)
    icon_draw.line([(right_x, top_y), (right_x, bot_y)], fill=(255, 92, 168, 255), width=stem_w)
    icon_draw.ellipse([right_x - stem_w/2, top_y - stem_w/2, right_x + stem_w/2, top_y + stem_w/2], fill=(255, 92, 168, 255))

    # Bottom curved bridge connecting both (Split - Emerald Green / Gradient)
    # Arc / rounded bottom for U
    bbox = [left_x - stem_w/2, bot_y - corner_curve, right_x + stem_w/2, bot_y + corner_curve]
    icon_draw.arc(bbox, start=0, end=180, fill=(25, 245, 139, 255), width=stem_w)

    # Central Crossbar with Diamond Nexus ("H" bridge connecting Hisaab, Split, Party)
    cross_y = mid_y - w * 0.03
    icon_draw.line([(left_x, cross_y), (right_x, cross_y)], fill=(241, 239, 252, 230), width=int(stem_w * 0.65))

    # Central glowing diamond / hexagon node
    node_r = int(w * 0.065)
    node_pts = [
        (center_x, cross_y - node_r),
        (center_x + node_r * 0.85, cross_y),
        (center_x, cross_y + node_r),
        (center_x - node_r * 0.85, cross_y),
    ]
    icon_draw.polygon(node_pts, fill=(0, 240, 255, 255), outline=(255, 255, 255, 255))

    # Inner core highlight
    inner_r = node_r * 0.4
    inner_pts = [
        (center_x, cross_y - inner_r),
        (center_x + inner_r * 0.85, cross_y),
        (center_x, cross_y + inner_r),
        (center_x - inner_r * 0.85, cross_y),
    ]
    icon_draw.polygon(inner_pts, fill=(255, 255, 255, 255))

    # Three decorative accent dots (Trinity: Hisaab, Split, Party)
    dot_r = int(w * 0.016)
    # Cyan dot
    icon_draw.ellipse([left_x - dot_r, top_y - w * 0.06 - dot_r, left_x + dot_r, top_y - w * 0.06 + dot_r], fill=(0, 240, 255, 255))
    # Magenta dot
    icon_draw.ellipse([right_x - dot_r, top_y - w * 0.06 - dot_r, right_x + dot_r, top_y - w * 0.06 + dot_r], fill=(255, 92, 168, 255))
    # Emerald dot
    icon_draw.ellipse([center_x - dot_r, bot_y + corner_curve + w * 0.04 - dot_r, center_x + dot_r, bot_y + corner_curve + w * 0.04 + dot_r], fill=(25, 245, 139, 255))

    # Create neon glow layer for the insignia
    glow_layer = icon_layer.filter(ImageFilter.GaussianBlur(int(w * 0.035)))
    glow_layer2 = icon_layer.filter(ImageFilter.GaussianBlur(int(w * 0.015)))

    # Composite everything
    combined = Image.alpha_composite(bg_final, glow_layer)
    combined = Image.alpha_composite(combined, glow_layer2)
    combined = Image.alpha_composite(combined, icon_layer)

    # Downsample cleanly with high-quality Lanczos resampling
    final_img = combined.resize((size, size), Image.Resampling.LANCZOS)
    return final_img

def main():
    os.makedirs("assets/images", exist_ok=True)
    
    # 1. Generate master logo
    print("Generating assets/images/app_logo.png...")
    logo_512 = create_logo(512, is_round=False)
    logo_512.save("assets/images/app_logo.png", "PNG")
    
    logo_circle_512 = create_logo(512, is_round=True)
    logo_circle_512.save("assets/images/app_logo_circle.png", "PNG")
    
    # 2. Generate Android launcher icons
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
        
        # Standard square/squircle icon
        icon = create_logo(px, is_round=False)
        icon.save(os.path.join(folder, "ic_launcher.png"), "PNG")
        
        # Round icon
        icon_round = create_logo(px, is_round=True)
        icon_round.save(os.path.join(folder, "ic_launcher_round.png"), "PNG")
        print(f"Generated {dir_name} ({px}x{px})")

    print("All icons successfully generated!")

if __name__ == "__main__":
    main()

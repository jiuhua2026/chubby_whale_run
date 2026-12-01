import os
from PIL import Image, ImageDraw

ROOT = r"d:\jiuhua_games\chubby_whale_run"
OUT_DIR = os.path.join(ROOT, "sprites", "ui")
PREVIEW_PATH = r"C:\Users\25941\.gemini\antigravity\brain\402921d3-5f6d-4dac-b32d-fc51335c5273\scratch\ui_slate_preview.png"

# Exact palette derived from sprites/ui/panel_frame.png + HUD aqua/gold accents
C_OUTLINE = (4, 8, 17, 255)        # #040811
C_SHADOW = (6, 11, 20, 255)        # #060b14
C_BG_DEEP = (8, 17, 31, 244)       # #08111f
C_BG_SLATE = (13, 25, 42, 248)     # #0d192a
C_STONE_DARK = (19, 34, 56, 255)   # #132238
C_STONE_MID = (29, 51, 80, 255)    # #1d3350
C_STONE_BODY = (39, 65, 98, 255)   # #274162
C_STONE_HI = (51, 84, 123, 255)    # #33547b
C_STONE_RIM = (76, 116, 161, 255)  # #4c74a1
C_AQUA_DARK = (14, 58, 86, 255)
C_AQUA_MID = (26, 98, 136, 255)
C_AQUA_HI = (56, 172, 212, 255)
C_AQUA_GLOW = (136, 242, 255, 255)
C_GOLD_DARK = (92, 54, 26, 255)    # #5c361a
C_GOLD_MID = (184, 124, 59, 255)   # #b87c3b
C_GOLD_HI = (242, 200, 121, 255)   # #f2c879
C_GOLD_GLINT = (255, 242, 188, 255)
C_MINT_DARK = (24, 84, 72, 255)
C_MINT_MID = (52, 168, 136, 255)
C_MINT_HI = (118, 236, 192, 255)

# Warm Tavern Shipwreck Wood + Jade/Crimson button accents (matching shop_bg.png)
C_WOOD_OUT = (11, 7, 6, 255)
C_WOOD_DEEP = (24, 15, 13, 255)
C_WOOD_DARK = (52, 30, 22, 255)
C_WOOD_MID = (86, 51, 35, 255)
C_WOOD_BODY = (116, 70, 46, 255)
C_WOOD_HI = (156, 102, 66, 255)
C_WOOD_RIM = (188, 132, 86, 255)

C_JADE_DARK = (14, 52, 38, 255)
C_JADE_MID = (26, 94, 68, 255)
C_JADE_HI = (56, 168, 122, 255)
C_JADE_GLOW = (152, 255, 206, 255)

C_CRIM_DARK = (46, 18, 22, 255)
C_CRIM_MID = (92, 38, 44, 255)
C_CRIM_HI = (152, 68, 76, 255)
C_CRIM_GLOW = (232, 146, 148, 255)


def px2(im: Image.Image, gx: int, gy: int, col: tuple, step: int = 2) -> None:
    """Plot one logical 2x2 pixel block (matching panel_frame.png crisp pixel grid)."""
    w, h = im.size
    for dy in range(step):
        for dx in range(step):
            x, y = gx * step + dx, gy * step + dy
            if 0 <= x < w and 0 <= y < h:
                im.putpixel((x, y), col)


def fill_rect2(im: Image.Image, gx0: int, gy0: int, gx1: int, gy1: int, col: tuple, step: int = 2) -> None:
    for gy in range(gy0, gy1):
        for gx in range(gx0, gx1):
            px2(im, gx, gy, col, step)


def draw_rivet(im: Image.Image, gx: int, gy: int, gold: bool = True) -> None:
    # 2x2 logical block (4x4 real px) beveled rivet
    if gold:
        px2(im, gx, gy, C_GOLD_HI)
        px2(im, gx + 1, gy, C_GOLD_MID)
        px2(im, gx, gy + 1, C_GOLD_MID)
        px2(im, gx + 1, gy + 1, C_GOLD_DARK)
    else:
        px2(im, gx, gy, C_STONE_RIM)
        px2(im, gx + 1, gy, C_STONE_HI)
        px2(im, gx, gy + 1, C_STONE_BODY)
        px2(im, gx + 1, gy + 1, C_STONE_DARK)


def make_slot(w_px: int, h_px: int, fill_c: tuple, border_dark: tuple, border_mid: tuple,
              border_hi: tuple, corner_gold: bool = False, aqua_corner: bool = False) -> Image.Image:
    im = Image.new("RGBA", (w_px, h_px), (0, 0, 0, 0))
    gw, gh = w_px // 2, h_px // 2
    # Main rounded-corner pixel silhouette (missing 1 corner block)
    fill_rect2(im, 1, 0, gw - 1, gh, C_OUTLINE)
    fill_rect2(im, 0, 1, gw, gh - 1, C_OUTLINE)
    # Border ring
    fill_rect2(im, 1, 1, gw - 1, gh - 1, border_mid)
    # Top & Left highlight bevel
    fill_rect2(im, 2, 1, gw - 2, 2, border_hi)
    fill_rect2(im, 1, 2, 2, gh - 2, border_hi)
    # Bottom & Right deeper bevel
    fill_rect2(im, 2, gh - 2, gw - 2, gh - 1, border_dark)
    fill_rect2(im, gw - 2, 2, gw - 1, gh - 2, border_dark)
    # Inner dark recess outline
    fill_rect2(im, 2, 2, gw - 2, gh - 2, C_SHADOW)
    # Inner fill
    fill_rect2(im, 3, 3, gw - 3, gh - 3, fill_c)
    # Subtle top inner shadow line
    fill_rect2(im, 3, 3, gw - 3, 4, C_OUTLINE)
    # Corner accents
    if corner_gold:
        for cx, cy in [(1, 1), (gw - 2, 1), (1, gh - 2), (gw - 2, gh - 2)]:
            px2(im, cx, cy, C_GOLD_HI)
        px2(im, 2, 1, C_GOLD_MID)
        px2(im, gw - 3, 1, C_GOLD_MID)
    elif aqua_corner:
        for cx, cy in [(1, 1), (gw - 2, 1), (1, gh - 2), (gw - 2, gh - 2)]:
            px2(im, cx, cy, C_MINT_HI)
    else:
        px2(im, 2, 1, C_STONE_RIM)
        px2(im, 1, 2, C_STONE_RIM)
    return im


def make_button(w_px: int, h_px: int, palette: dict, state: str = "normal") -> Image.Image:
    im = Image.new("RGBA", (w_px, h_px), (0, 0, 0, 0))
    gw, gh = w_px // 2, h_px // 2
    y_shift = 1 if state == "pressed" else 0
    lip_h = 1 if state == "pressed" else 2

    top = y_shift
    bot = gh
    # Outer outline
    fill_rect2(im, 1, top, gw - 1, bot, C_OUTLINE)
    fill_rect2(im, 0, top + 1, gw, bot - 1, C_OUTLINE)

    # Bottom 3D lip
    lip_top = bot - 1 - lip_h
    fill_rect2(im, 1, lip_top, gw - 1, bot - 1, palette["lip"])

    # Face body
    face_top = top + 1
    face_bot = lip_top
    fill_rect2(im, 1, face_top, gw - 1, face_bot, palette["face"])

    # Top & side bevels
    fill_rect2(im, 2, face_top, gw - 2, face_top + 1, palette["hi"])
    fill_rect2(im, 1, face_top + 1, 2, face_bot, palette["side"])
    fill_rect2(im, gw - 2, face_top + 1, gw - 1, face_bot, palette["side_dark"])
    fill_rect2(im, 2, face_bot - 1, gw - 2, face_bot, palette["bot_edge"])

    # Corner studs / glints
    px2(im, 2, face_top, palette["glint"])
    px2(im, 3, face_top, palette["glint"])
    if palette.get("rivets"):
        px2(im, 2, face_top + 1, palette["rivet"])
        px2(im, gw - 3, face_top + 1, palette["rivet"])
        px2(im, 2, face_bot - 2, palette["rivet"])
        px2(im, gw - 3, face_bot - 2, palette["rivet"])
    return im


def make_stage_frame(w_px: int = 64, h_px: int = 64) -> Image.Image:
    im = Image.new("RGBA", (w_px, h_px), (0, 0, 0, 0))
    gw, gh = w_px // 2, h_px // 2
    # Deep sea slate porthole frame with brass rivets and aqua inner glow rim
    fill_rect2(im, 1, 0, gw - 1, gh, C_OUTLINE)
    fill_rect2(im, 0, 1, gw, gh - 1, C_OUTLINE)
    fill_rect2(im, 1, 1, gw - 1, gh - 1, C_STONE_BODY)
    fill_rect2(im, 2, 1, gw - 2, 2, C_STONE_RIM)
    fill_rect2(im, 1, 2, 2, gh - 2, C_STONE_HI)
    fill_rect2(im, 2, gh - 2, gw - 2, gh - 1, C_STONE_DARK)
    fill_rect2(im, gw - 2, 2, gw - 1, gh - 2, C_STONE_DARK)

    # Inner recessed aqua bezel
    fill_rect2(im, 4, 4, gw - 4, gh - 4, C_SHADOW)
    fill_rect2(im, 5, 5, gw - 5, gh - 5, C_AQUA_MID)
    fill_rect2(im, 6, 6, gw - 6, gh - 6, C_OUTLINE)
    # Keep inner center transparent so gradient/bubbles/spotlight show cleanly!
    fill_rect2(im, 7, 7, gw - 7, gh - 7, (0, 0, 0, 0))

    # 4 corner brass rivets
    draw_rivet(im, 2, 2, True)
    draw_rivet(im, gw - 4, 2, True)
    draw_rivet(im, 2, gh - 4, True)
    draw_rivet(im, gw - 4, gh - 4, True)
    # Subtle stone cracks matching panel_frame.png
    px2(im, 8, 2, C_STONE_DARK)
    px2(im, 18, gh - 3, C_STONE_DARK)
    return im


def make_wood_beam(w_px: int = 64, h_px: int = 48) -> Image.Image:
    """Warm shipwreck tavern wood beam 9-slice frame with brass rivets and dark inner counter recess."""
    im = Image.new("RGBA", (w_px, h_px), (0, 0, 0, 0))
    gw, gh = w_px // 2, h_px // 2
    fill_rect2(im, 1, 0, gw - 1, gh, C_WOOD_OUT)
    fill_rect2(im, 0, 1, gw, gh - 1, C_WOOD_OUT)
    # Outer wood frame
    fill_rect2(im, 1, 1, gw - 1, gh - 1, C_WOOD_MID)
    fill_rect2(im, 2, 1, gw - 2, 2, C_WOOD_RIM)
    fill_rect2(im, 2, 2, gw - 2, 3, C_WOOD_HI)
    fill_rect2(im, 1, 2, 2, gh - 2, C_WOOD_HI)
    fill_rect2(im, 2, gh - 2, gw - 2, gh - 1, C_WOOD_DARK)
    fill_rect2(im, gw - 2, 2, gw - 1, gh - 2, C_WOOD_DARK)
    # Recessed inner counter background
    fill_rect2(im, 4, 4, gw - 4, gh - 4, C_WOOD_OUT)
    fill_rect2(im, 5, 5, gw - 5, gh - 5, C_WOOD_DEEP)
    # Subtle inner top/bottom bevel & wood grain ticks inside border
    fill_rect2(im, 5, 5, gw - 5, 6, (34, 21, 18, 255))
    fill_rect2(im, 5, gh - 6, gw - 5, gh - 5, (42, 26, 21, 255))
    for gx in (9, 14, 20):
        px2(im, gx, 2, C_WOOD_DARK)
        px2(im, gx + 1, gh - 3, C_WOOD_OUT)
    # 4 corner brass rivets
    draw_rivet(im, 2, 2, True)
    draw_rivet(im, gw - 4, 2, True)
    draw_rivet(im, 2, gh - 4, True)
    draw_rivet(im, gw - 4, gh - 4, True)
    return im


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    generated = []

    # 1. Slots
    s_norm = make_slot(48, 48, C_BG_SLATE, C_STONE_DARK, C_STONE_BODY, C_STONE_HI)
    s_sel = make_slot(48, 48, (20, 42, 68, 250), C_GOLD_DARK, C_GOLD_MID, C_GOLD_HI, corner_gold=True)
    s_eq = make_slot(48, 48, (14, 38, 46, 250), C_MINT_DARK, C_MINT_MID, C_MINT_HI, aqua_corner=True)
    for name, img in [
        ("slot_slate.png", s_norm),
        ("slot_slate_selected.png", s_sel),
        ("slot_slate_equipped.png", s_eq),
    ]:
        img.save(os.path.join(OUT_DIR, name))
        generated.append((name, img))

    # 2. Tactile 9-slice pixel buttons
    pal_slate = {
        "normal": {
            "face": C_STONE_BODY, "hi": C_STONE_RIM, "side": C_STONE_HI,
            "side_dark": C_STONE_MID, "bot_edge": C_STONE_DARK, "lip": C_STONE_DARK,
            "glint": (124, 168, 214, 255), "rivets": True, "rivet": C_STONE_HI,
        },
        "hover": {
            "face": (50, 86, 128, 255), "hi": (108, 164, 218, 255), "side": C_STONE_RIM,
            "side_dark": C_STONE_BODY, "bot_edge": C_STONE_MID, "lip": C_STONE_DARK,
            "glint": (188, 228, 255, 255), "rivets": True, "rivet": C_AQUA_HI,
        },
        "pressed": {
            "face": C_STONE_MID, "hi": C_STONE_BODY, "side": C_STONE_DARK,
            "side_dark": C_STONE_DARK, "bot_edge": C_SHADOW, "lip": C_SHADOW,
            "glint": C_STONE_RIM, "rivets": True, "rivet": C_STONE_BODY,
        },
    }
    pal_aqua = {
        "normal": {
            "face": (22, 84, 118, 255), "hi": C_AQUA_HI, "side": C_AQUA_MID,
            "side_dark": C_AQUA_DARK, "bot_edge": (10, 40, 62, 255), "lip": (8, 30, 48, 255),
            "glint": C_AQUA_GLOW, "rivets": True, "rivet": C_GOLD_HI,
        },
        "hover": {
            "face": (30, 110, 152, 255), "hi": (104, 216, 245, 255), "side": C_AQUA_HI,
            "side_dark": C_AQUA_MID, "bot_edge": C_AQUA_DARK, "lip": (10, 38, 58, 255),
            "glint": (220, 252, 255, 255), "rivets": True, "rivet": C_GOLD_GLINT,
        },
        "pressed": {
            "face": (16, 66, 94, 255), "hi": C_AQUA_MID, "side": C_AQUA_DARK,
            "side_dark": (10, 38, 58, 255), "bot_edge": C_OUTLINE, "lip": C_OUTLINE,
            "glint": C_AQUA_HI, "rivets": True, "rivet": C_GOLD_MID,
        },
    }
    pal_amber = {
        "normal": {
            "face": (146, 96, 44, 255), "hi": C_GOLD_HI, "side": C_GOLD_MID,
            "side_dark": (118, 72, 32, 255), "bot_edge": C_GOLD_DARK, "lip": (62, 34, 14, 255),
            "glint": C_GOLD_GLINT, "rivets": True, "rivet": C_GOLD_GLINT,
        },
        "hover": {
            "face": (176, 118, 54, 255), "hi": C_GOLD_GLINT, "side": C_GOLD_HI,
            "side_dark": C_GOLD_MID, "bot_edge": (118, 72, 32, 255), "lip": C_GOLD_DARK,
            "glint": (255, 252, 232, 255), "rivets": True, "rivet": (255, 250, 220, 255),
        },
        "pressed": {
            "face": (118, 74, 34, 255), "hi": C_GOLD_MID, "side": C_GOLD_DARK,
            "side_dark": C_GOLD_DARK, "bot_edge": (50, 26, 10, 255), "lip": C_OUTLINE,
            "glint": C_GOLD_HI, "rivets": True, "rivet": C_GOLD_MID,
        },
    }

    pal_jade = {
        "normal": {
            "face": C_JADE_MID, "hi": C_JADE_HI, "side": (42, 134, 96, 255),
            "side_dark": C_JADE_DARK, "bot_edge": (12, 42, 30, 255), "lip": (8, 30, 22, 255),
            "glint": C_JADE_GLOW, "rivets": True, "rivet": C_GOLD_HI,
        },
        "hover": {
            "face": (34, 122, 88, 255), "hi": (92, 214, 164, 255), "side": C_JADE_HI,
            "side_dark": C_JADE_MID, "bot_edge": C_JADE_DARK, "lip": (10, 38, 28, 255),
            "glint": (214, 255, 236, 255), "rivets": True, "rivet": C_GOLD_GLINT,
        },
        "pressed": {
            "face": (20, 74, 52, 255), "hi": C_JADE_MID, "side": C_JADE_DARK,
            "side_dark": (10, 38, 28, 255), "bot_edge": C_OUTLINE, "lip": C_OUTLINE,
            "glint": C_JADE_HI, "rivets": True, "rivet": C_GOLD_MID,
        },
    }
    pal_crimson = {
        "normal": {
            "face": C_CRIM_MID, "hi": C_CRIM_HI, "side": (124, 52, 60, 255),
            "side_dark": C_CRIM_DARK, "bot_edge": (36, 14, 18, 255), "lip": (24, 9, 12, 255),
            "glint": C_CRIM_GLOW, "rivets": True, "rivet": C_GOLD_MID,
        },
        "hover": {
            "face": (118, 50, 58, 255), "hi": (192, 94, 102, 255), "side": C_CRIM_HI,
            "side_dark": C_CRIM_MID, "bot_edge": C_CRIM_DARK, "lip": (34, 12, 16, 255),
            "glint": (255, 206, 206, 255), "rivets": True, "rivet": C_GOLD_HI,
        },
        "pressed": {
            "face": (70, 28, 34, 255), "hi": C_CRIM_MID, "side": C_CRIM_DARK,
            "side_dark": (34, 12, 16, 255), "bot_edge": C_OUTLINE, "lip": C_OUTLINE,
            "glint": C_CRIM_HI, "rivets": True, "rivet": C_GOLD_DARK,
        },
    }

    for family, pals in [
        ("slate", pal_slate), ("aqua", pal_aqua), ("amber", pal_amber),
        ("jade", pal_jade), ("crimson", pal_crimson),
    ]:
        for st in ("normal", "hover", "pressed"):
            fname = f"btn_{family}_{st}.png"
            im = make_button(48, 36, pals[st], st)
            im.save(os.path.join(OUT_DIR, fname))
            generated.append((fname, im))

    # 3. Stage frame (dressing stage porthole rim) + Shop warm wood beam & tray recesses
    st_im = make_stage_frame(64, 64)
    st_im.save(os.path.join(OUT_DIR, "stage_frame.png"))
    generated.append(("stage_frame.png", st_im))

    wb_im = make_wood_beam(64, 48)
    wb_im.save(os.path.join(OUT_DIR, "shop_beam_wood.png"))
    generated.append(("shop_beam_wood.png", wb_im))

    ts_norm = make_slot(48, 48, (24, 16, 13, 248), C_WOOD_DARK, C_WOOD_BODY, C_WOOD_HI)
    ts_lit = make_slot(48, 48, (34, 24, 18, 252), C_WOOD_MID, C_WOOD_HI, C_WOOD_RIM)
    ts_crisp = make_slot(48, 48, (42, 30, 16, 252), C_GOLD_DARK, C_GOLD_MID, C_GOLD_HI, corner_gold=True)
    for name, img in [
        ("shop_tray_slot.png", ts_norm),
        ("shop_tray_slot_lit.png", ts_lit),
        ("shop_tray_slot_crisp.png", ts_crisp),
    ]:
        img.save(os.path.join(OUT_DIR, name))
        generated.append((name, img))

    # 4. Preview sheet (upscaled crisp 2x for readability)
    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)
    cols = 4
    cw, ch = 156, 128
    rows = (len(generated) + cols - 1) // cols
    board = Image.new("RGB", (cols * cw, rows * ch), (20, 26, 36))
    draw = ImageDraw.Draw(board)
    for idx, (name, img) in enumerate(generated):
        r, c = idx // cols, idx % cols
        ox, oy = c * cw, r * ch
        scaled = img.resize((img.width * 2, img.height * 2), Image.NEAREST)
        if scaled.width > cw - 12 or scaled.height > ch - 28:
            sc = min((cw - 12) / img.width, (ch - 28) / img.height)
            scaled = img.resize((int(img.width * sc), int(img.height * sc)), Image.NEAREST)
        board.paste(scaled, (ox + (cw - scaled.width) // 2, oy + (ch - 24 - scaled.height) // 2), scaled)
        draw.text((ox + 8, oy + ch - 20), name, fill=(210, 228, 244))
    board.save(PREVIEW_PATH)
    print(f"[OK] generated {len(generated)} UI pixel sprites -> {PREVIEW_PATH}")


if __name__ == "__main__":
    main()

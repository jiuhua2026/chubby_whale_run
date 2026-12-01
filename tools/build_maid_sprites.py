#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
build_maid_sprites.py —— 将重绘后的深海女仆原皮三套高清精灵表（含蓝青渐变鲸尾）
通过连通域精确隔离帧、对齐色彩分布、缩放至项目统一身高基准 131.6px，并生成 PNG + JSON 锚点。
"""

import argparse
import json
import os
import statistics
import sys
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

from PIL import Image, ImageChops, ImageDraw
import slice_shop_assets as ssa
import slice_spritesheet as sss

ART_DIR = r"C:\Users\25941\.gemini\antigravity\brain\402921d3-5f6d-4dac-b32d-fc51335c5273"
SCRATCH_DIR = os.path.join(ART_DIR, "scratch")

RAW_SHEETS = {
    "run": {
        "path": os.path.join(ART_DIR, "deep_sea_maid_whale_run_4x2_1796090967945.jpg"),
        "expected": 8,
        "fps": 20,
    },
    "jump": {
        "path": os.path.join(ART_DIR, "deep_sea_maid_whale_jump_5x2_1796091521628.jpg"),
        "expected": 10,
        "fps": 12,
    },
    "slide": {
        "path": os.path.join(ART_DIR, "whale_maid_slide_5x2_v2_1796091005699.jpg"),
        "expected": 10,
        "fps": 12,
    },
}

TARGET_STANDING_H = 131.6
# 跑姿屈膝微前倾而 jump[9]/slide[9] 笔直站立，按纯头部与裙身体量向 run 看齐后微调缩放倍率
BODY_MATCH_BOOST = {
    "run": 1.0,
    "jump": 1.043,
    "slide": 1.150,
}


def clean_trapped_midgray_pockets(im_rgba: Image.Image, src_rgb: Image.Image) -> Image.Image:
    """清除头发/鲸尾/裙摆/呆毛围合处未被外部洪泛触及的封闭中性灰背景空洞。"""
    w, h = im_rgba.size
    rgb = src_rgb.convert("RGB")
    spx = rgb.load()
    # Sample sheet corner median as exact background color
    samples = [spx[2, 2], spx[w - 3, 2], spx[2, h - 3], spx[w - 3, h - 3]]
    bgr = sorted(s[0] for s in samples)[1]
    bgg = sorted(s[1] for s in samples)[1]
    bgb = sorted(s[2] for s in samples)[1]

    px = im_rgba.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            chroma = max(r, g, b) - min(r, g, b)
            dist = max(abs(r - bgr), abs(g - bgg), abs(b - bgb))
            # Neutral mid-gray matching #6e6e6e background (never touches navy dress, white lace, skin, or blue tail!)
            if chroma <= 16 and dist <= 22:
                px[x, y] = (0, 0, 0, 0)
    return im_rgba


def key_and_segment(path: str) -> tuple:
    im = Image.open(path)
    keyed = ssa.remove_gray_bg(im, bg_tol=24, chroma_tol=18, internal_tol=18, internal_min_area=12)
    keyed = clean_trapped_midgray_pockets(keyed, im)
    w, h = keyed.size
    blobs, labels = sss.find_blobs(keyed, min_area=60)
    big = [b for b in blobs if b["n"] >= 800]
    small = [b for b in blobs if b["n"] < 800]
    bands = sss.find_bands(big, w, h)
    ordered = sss.order_frames(big, bands)
    return keyed, w, h, ordered, bands, small, labels


def _extract_isolated_crop(keyed: Image.Image, w: int, labels, b: dict, valid_ids: set) -> Image.Image:
    x0, y0, x1, y1 = b["x0"], b["y0"], b["x1"], b["y1"]
    crop = keyed.crop((x0, y0, x1 + 1, y1 + 1))
    m = Image.new("L", crop.size, 0)
    pm = m.load()
    for yy in range(y0, y1 + 1):
        base = yy * w
        dy = yy - y0
        for xx in range(x0, x1 + 1):
            if labels[base + xx] in valid_ids:
                pm[xx - x0, dy] = 255
    crop.putalpha(ImageChops.multiply(crop.getchannel("A"), m))
    return crop


def _headcap_graft_weight(rx: float, ry: float) -> float:
    """在参考帧(run_01)局部坐标内生成平滑遮罩，覆写头顶呆毛、蕾丝发箍及上冠发顶，消除两排发箍结构跳变。"""
    # 垂向范围：发箍与蝴蝶结上缘区 (134..172) 深延至 73..80 盖掉第2排多出的白边角；前额发区柔和淡出
    if 134.0 <= rx <= 172.0:
        y_full, y_end = 73.0, 80.0
    elif 172.0 < rx <= 214.0:
        y_full, y_end = 66.0, 74.0
    else:
        y_full, y_end = 56.0, 66.0

    if ry >= y_end:
        wy = 0.0
    elif ry <= y_full:
        wy = 1.0
    else:
        wy = (y_end - ry) / (y_end - y_full)

    # 后脑发冠左侧柔和过渡 (124..136)，保留每帧各自飘动的长发与后脑轮廓
    if rx <= 124.0:
        wx_l = 0.0
    elif rx >= 136.0:
        wx_l = 1.0
    else:
        wx_l = (rx - 124.0) / 12.0

    # 前额右侧：发顶呆毛区(ry<=36)全覆盖，以下在 222..238 淡出保留各自前刘海轮廓
    if ry <= 36.0 or rx <= 222.0:
        wx_r = 1.0
    elif rx >= 238.0:
        wx_r = 0.0
    else:
        wx_r = (238.0 - rx) / 16.0

    return wy * wx_l * wx_r


def stabilize_run_headband(crops: list[Image.Image], ordered: list[dict], ref_idx: int = 1) -> tuple[list[Image.Image], list[tuple[float, float]]]:
    """用参考帧的单一硬质蕾丝发箍与头部前脸定位统一全部 run 帧：
    1) 用刚性眼部/前脸区域配准每帧头部偏移 (dx, dy)；
    2) 在安全扩边画布上将 ref 的帽兜+呆毛像素级融合进去，再紧凑裁剪；
    3) 返回锁定后的 (head_cx, foot_y_shift) 供精确 anchorX/anchorY 计算。
    """
    ref = crops[ref_idx]
    rw, rh = ref.size
    px_ref = ref.load()
    # 前脸+眉眼+前额发刚性特征块（避开后方飘动长发与发箍差异区）
    patch = [
        (x, y, px_ref[x, y])
        for y in range(42, 124)
        for x in range(158, rw - 2)
        if px_ref[x, y][3] > 200
    ]

    ref_cx_in_ref = ordered[ref_idx]["cx"] - ordered[ref_idx]["x0"]
    out_crops: list[Image.Image] = []
    out_anchors: list[tuple[float, float]] = []

    for i, c in enumerate(crops):
        cw, ch = c.size
        px_c = c.load()
        dx0 = cw - rw
        best = (1e18, dx0, 0)
        for dy in range(-8, 9):
            for dx in range(dx0 - 12, dx0 + 13):
                sad = 0
                for x, y, prgb in patch[::2]:
                    tx, ty = x + dx, y + dy
                    if 0 <= tx < cw and 0 <= ty < ch:
                        p = px_c[tx, ty]
                        if p[3] > 128:
                            sad += abs(p[0] - prgb[0]) + abs(p[1] - prgb[1]) + abs(p[2] - prgb[2])
                        else:
                            sad += 280
                    else:
                        sad += 280
                if sad < best[0]:
                    best = (sad, dx, dy)
        dx, dy = best[1], best[2]

        # 构建包含 ref 顶部和原帧全体的对齐画布，防止 dy<0 时呆毛顶部被裁
        min_x = min(0, dx)
        min_y = min(0, dy)
        max_x = max(cw, dx + rw)
        max_y = max(ch, dy + rh)
        canvas = Image.new("RGBA", (max_x - min_x, max_y - min_y), (0, 0, 0, 0))
        canvas.paste(c, (-min_x, -min_y))
        pc = canvas.load()

        for ry in range(min(rh, 82)):
            cy = dy + ry - min_y
            for rx in range(124, rw):
                wgt = _headcap_graft_weight(rx, ry)
                if wgt <= 0.0:
                    continue
                cx = dx + rx - min_x
                rp = px_ref[rx, ry]
                tp = pc[cx, cy]
                if wgt >= 0.999:
                    pc[cx, cy] = rp
                else:
                    ra, ta = rp[3], tp[3]
                    na = int(round(ra * wgt + ta * (1.0 - wgt)))
                    if ra > 16 and ta > 16:
                        nr = int(round(rp[0] * wgt + tp[0] * (1.0 - wgt)))
                        ng = int(round(rp[1] * wgt + tp[1] * (1.0 - wgt)))
                        nb = int(round(rp[2] * wgt + tp[2] * (1.0 - wgt)))
                        pc[cx, cy] = (nr, ng, nb, na)
                    elif ra > 16:
                        pc[cx, cy] = (rp[0], rp[1], rp[2], na)
                    else:
                        pc[cx, cy] = (tp[0], tp[1], tp[2], na)

        bbox = canvas.getbbox()
        bx0, by0, bx1, by1 = bbox
        trimmed = canvas.crop(bbox)
        # 锁定头部水平中心 = (ref 头部中心在画布位置) - 紧凑裁剪左偏移
        locked_cx = (dx + ref_cx_in_ref - min_x) - bx0
        # 脚底在 trimmed 内的 y（原底边 ch-1 映射后位置）
        foot_y = ((ch - 1) - min_y) - by0
        out_crops.append(trimmed)
        out_anchors.append((locked_cx, float(foot_y)))
        print(f"  [headlock] run_{i:02d}: face_shift=({dx:+d},{dy:+d}) sad={best[0]//max(1,len(patch)//2)} "
              f"size {cw}x{ch}->{trimmed.width}x{trimmed.height} cx={locked_cx:.1f}")

    return out_crops, out_anchors


def _smoothstep(edge0: float, edge1: float, x: float) -> float:
    if x <= edge0:
        return 0.0
    if x >= edge1:
        return 1.0
    t = (x - edge0) / (edge1 - edge0)
    return t * t * (3.0 - 2.0 * t)


def refine_jump_hair_and_outline(crop: Image.Image, frame_idx: int) -> Image.Image:
    """在缩放到最终分辨率前修复 jump 的发尾过曝亮青团及缺失的深藏蓝外描边（重点针对下落帧 06/07）。"""
    im = crop.copy()
    w, h = im.size
    px = im.load()

    # 1) 对第 6、7 帧向上炸开的背发收敛浅青分布范围，恢复深宝蓝发根→发梢 25% 柔和渐变
    if frame_idx in (6, 7):
        if frame_idx == 6:
            root_x, root_y = 108.0, 56.0
            d_sapphire, d_tip = 48.0, 96.0
            in_hair = lambda x, y: (x < 104 and y < 118) and not (x >= 70 and y >= 72)
            in_outline = lambda x, y: (x < 96 and y < 115) and not (x >= 68 and y >= 72)
        else:
            root_x, root_y = 96.0, 78.0
            d_sapphire, d_tip = 34.0, 74.0
            in_hair = lambda x, y: (x < 95 and y < 146) and not (x >= 60 and y >= 76)
            in_outline = lambda x, y: (x < 78 and 46 <= y < 145)

        for y in range(h):
            for x in range(w):
                if not in_hair(x, y):
                    continue
                r, g, b, a = px[x, y]
                if a < 120:
                    continue
                # 只处理亮青/浅天蓝发丝（保留深宝蓝与暗影线条不动）
                if b > 145 and g > 105 and (b - r) > 28:
                    dist = ((x - root_x) ** 2 + (y - root_y) ** 2) ** 0.5
                    keep_cyan = _smoothstep(d_sapphire, d_tip, dist)
                    sap_mix = 1.0 - keep_cyan
                    if sap_mix > 0.02:
                        lum = 0.299 * r + 0.587 * g + 0.114 * b
                        # 按原明暗褶皱映射到深宝蓝发色（保持丝缕光影层次）
                        sr = max(24, min(110, int(round(lum * 0.44))))
                        sg = max(38, min(145, int(round(lum * 0.62))))
                        sb = max(92, min(188, int(round(lum * 1.02 + 12))))
                        wgt = sap_mix * 0.86
                        r = int(round(r * (1.0 - wgt) + sr * wgt))
                        g = int(round(g * (1.0 - wgt) + sg * wgt))
                        b = int(round(b * (1.0 - wgt) + sb * wgt))
                        px[x, y] = (r, g, b, a)

        # 2) 为 jump_06 / 07 缺失暗边的外露亮青发梢补回闭合深藏蓝描边（缩至 0.488x 后呈自然 1px 描边）
        orig = im.copy()
        opx = orig.load()
        ink = (28, 34, 68)
        for y in range(2, h - 2):
            for x in range(2, w - 2):
                if not in_outline(x, y):
                    continue
                r, g, b, a = opx[x, y]
                if a < 100 or (r + g + b) <= 235:
                    continue
                # 检查距透明背景的距离：1px 邻域 / 2px 邻域
                has_sky_1 = any(opx[x + dx, y + dy][3] < 60 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))
                has_sky_2 = has_sky_1 or any(
                    opx[x + dx, y + dy][3] < 60
                    for dx, dy in ((-2, 0), (2, 0), (0, -2), (0, 2), (-1, -1), (1, -1), (-1, 1), (1, 1))
                )
                if has_sky_1:
                    wgt = 0.86
                elif has_sky_2:
                    wgt = 0.44
                else:
                    continue
                nr = int(round(r * (1.0 - wgt) + ink[0] * wgt))
                ng = int(round(g * (1.0 - wgt) + ink[1] * wgt))
                nb = int(round(b * (1.0 - wgt) + ink[2] * wgt))
                px[x, y] = (nr, ng, nb, a)

    # 3) 全部 jump 帧发尾亮青高光温和限幅，防止 LUT 后发尖过曝泛白
    lim_x = int(w * 0.56)
    lim_y = int(h * 0.65)
    for y in range(lim_y):
        for x in range(lim_x):
            r, g, b, a = px[x, y]
            if a > 160 and b > 196 and g > 150 and r < 145 and (b - r) > 45:
                over = b - 196
                scale_down = (196.0 + over * 0.40) / float(b)
                px[x, y] = (int(round(r * scale_down)), int(round(g * scale_down)), int(round(b * scale_down)), a)

    return im


def build_combined_sheet_preview(outdir: str, out_png: str) -> None:
    cw, ch = 138, 152
    cols = 10
    rows_data = []
    for act in ("run", "jump", "slide"):
        j = json.load(open(os.path.join(outdir, act, f"{act}.json"), encoding="utf-8"))
        rows_data.append((act, j["frames"]))

    board = Image.new("RGB", (cols * cw, 3 * ch), (28, 34, 46))
    draw = ImageDraw.Draw(board)
    for r, (act, frames) in enumerate(rows_data):
        for c, fr in enumerate(frames):
            ox, oy = c * cw, r * ch
            for yy in range(oy, oy + ch - 22, 12):
                for xx in range(ox, ox + cw, 12):
                    col = (146, 152, 162) if (((xx // 12) + (yy // 12)) % 2 == 0) else (102, 108, 118)
                    draw.rectangle([xx, yy, min(xx + 11, ox + cw - 1), min(yy + 11, oy + ch - 23)], fill=col)
            im = Image.open(os.path.join(outdir, act, fr["file"])).convert("RGBA")
            px = ox + int(round(cw * 0.5 - fr["anchorX"]))
            py = oy + ch - 26 - int(round(fr["anchorY"]))
            board.paste(im, (px, py), im)
            # Red ground baseline + anchor dot
            draw.line([(ox + 6, oy + ch - 26), (ox + cw - 6, oy + ch - 26)], fill=(255, 95, 95))
            draw.text((ox + 5, oy + ch - 18), f"{act}_{c:02d} {im.width}x{im.height}", fill=(220, 236, 250))

    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    board.save(out_png)
    print(f"[OK] combined anchored preview -> {out_png}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="Write directly into sprites/run|jump|slide")
    args = ap.parse_args()

    outdir = os.path.join(ROOT, "sprites") if args.apply else os.path.join(SCRATCH_DIR, "maid_out")
    os.makedirs(outdir, exist_ok=True)

    # 1. Key all 3 sheets and measure raw standing heights
    parsed = {}
    for act, cfg in RAW_SHEETS.items():
        keyed, w, h, ordered, bands, small, labels = key_and_segment(cfg["path"])
        hs = [b["y1"] - b["y0"] + 1 for b in ordered]
        ws = [b["x1"] - b["x0"] + 1 for b in ordered]
        print(f"[{act}] blobs={len(ordered)}/{cfg['expected']} bands={len(bands)} small={len(small)}")
        print(f"        raw_h={hs}  raw_w={ws}")
        if len(ordered) != cfg["expected"]:
            raise RuntimeError(f"{act} expected {cfg['expected']} blobs, got {len(ordered)}")
        parsed[act] = (keyed, w, h, ordered, bands, small, labels)

    # 2. Compute standing scale relative to TARGET_STANDING_H (131.6)
    run_hs = [b["y1"] - b["y0"] + 1 for b in parsed["run"][3]]
    run_med_h = statistics.median(run_hs)
    jump_stand_h = parsed["jump"][3][9]["y1"] - parsed["jump"][3][9]["y0"] + 1
    slide_stand_h = parsed["slide"][3][9]["y1"] - parsed["slide"][3][9]["y0"] + 1

    scales = {
        "run": run_med_h / (TARGET_STANDING_H * BODY_MATCH_BOOST["run"]),
        "jump": jump_stand_h / (TARGET_STANDING_H * BODY_MATCH_BOOST["jump"]),
        "slide": slide_stand_h / (TARGET_STANDING_H * BODY_MATCH_BOOST["slide"]),
    }
    print(f"[scales] run_med={run_med_h:.1f} -> {scales['run']:.4f} | jump[9]={jump_stand_h} (+4.3%) -> {scales['jump']:.4f} | slide[9]={slide_stand_h} (+15.0%) -> {scales['slide']:.4f}")

    # 3. Color & SV match jump + slide cleanly to run
    ref_im = parsed["run"][0]
    for act in ("run", "jump", "slide"):
        keyed, w, h, ordered, bands, small, labels = parsed[act]
        luts = None
        sv_luts = None
        if act != "run":
            luts = sss.build_color_lut(keyed, ref_im)
            graded = sss.apply_color_lut(keyed, luts)
            sv_luts = sss.build_sv_lut(graded, ref_im)
            sss.verify_color_lut(keyed, luts, ref_im, act, "run", sv_luts=sv_luts)

        # Save transparent keyed sheet temporarily in scratch for slice_sheet compatibility or slice directly
        bi_of = {}
        for i, (by0, by1) in enumerate(bands):
            for b in ordered:
                cy = (b["y0"] + b["y1"]) / 2.0
                if by0 <= cy <= by1:
                    bi_of[id(b)] = i

        # Attach small blobs (<800px, e.g. detached ahoge tip) within 20px of nearest main frame
        attached_ids = defaultdict(set)
        for b in ordered:
            attached_ids[id(b)].add(b["id"])
        for sb in small:
            sb_cx = (sb["x0"] + sb["x1"]) * 0.5
            sb_cy = (sb["y0"] + sb["y1"]) * 0.5
            best_b = None
            best_dist = 1e9
            for b in ordered:
                # Distance to frame bbox
                dx = max(b["x0"] - sb["x1"], sb["x0"] - b["x1"], 0)
                dy = max(b["y0"] - sb["y1"], sb["y0"] - b["y1"], 0)
                d = (dx * dx + dy * dy) ** 0.5
                if d <= 22.0 and d < best_dist:
                    best_dist = d
                    best_b = b
            if best_b is not None:
                attached_ids[id(best_b)].add(sb["id"])
                best_b["x0"] = min(best_b["x0"], sb["x0"])
                best_b["y0"] = min(best_b["y0"], sb["y0"])
                best_b["x1"] = max(best_b["x1"], sb["x1"])
                best_b["y1"] = max(best_b["y1"], sb["y1"])

        s = 1.0 / scales[act]
        band_bottom, band_top = {}, {}
        for b in ordered:
            bi = bi_of[id(b)]
            band_bottom[bi] = max(band_bottom.get(bi, 0), b["y1"])
            band_top[bi] = min(band_top.get(bi, 10 ** 9), b["y0"])

        act_dir = os.path.join(outdir, act)
        os.makedirs(act_dir, exist_ok=True)
        # Clear existing PNG frames cleanly when writing
        for fn in os.listdir(act_dir):
            if fn.endswith(".png") and fn.startswith(f"{act}_"):
                os.remove(os.path.join(act_dir, fn))

        raw_crops = [
            _extract_isolated_crop(keyed, w, labels, b, attached_ids[id(b)])
            for b in ordered
        ]
        locked_anchors = None
        if act == "run":
            raw_crops, locked_anchors = stabilize_run_headband(raw_crops, ordered, ref_idx=1)

        frames = []
        for i, (b, crop) in enumerate(zip(ordered, raw_crops)):
            x0, y0, x1, y1 = b["x0"], b["y0"], b["x1"], b["y1"]
            bi = bi_of[id(b)]
            fw, fh = crop.size
            if luts is not None:
                crop = sss.apply_color_lut(crop, luts)
            if sv_luts is not None:
                crop = sss.apply_sv_lut(crop, sv_luts)
            if act == "jump":
                crop = refine_jump_hair_and_outline(crop, i)
            crop = sss.resize_rgba(crop, (max(1, int(round(fw * s))), max(1, int(round(fh * s)))))

            if locked_anchors is not None:
                ax_px = round(locked_anchors[i][0] * s, 2)
                ay_px = round(locked_anchors[i][1] * s, 2)
            else:
                ax_px = round((b["cx"] - x0) * s, 2)
                ay_px = round((y1 - y0) * s, 2)

            name = f"{act}_{i:02d}.png"
            crop.save(os.path.join(act_dir, name))
            frames.append({
                "index": i,
                "band": bi,
                "file": name,
                "w": crop.width,
                "h": crop.height,
                "anchorX": ax_px,
                "anchorY": ay_px,
                "anchorYBand": round((band_bottom[bi] - y0) * s, 2),
                "srcBbox": [x0, y0, x1, y1],
                "srcCx": round(b["cx"], 1),
            })

        meta = {
            "action": act,
            "source": os.path.basename(RAW_SHEETS[act]["path"]),
            "sourceSize": [w, h],
            "sourceScale": round(scales[act], 4),
            "normalizedScale": 1.0,
            "resampleFactor": round(s, 6),
            "fps": RAW_SHEETS[act]["fps"],
            "colorMatch": None if luts is None else {
                "method": "histogram_specification(RGB->HSV-SV)",
                "reference": os.path.basename(RAW_SHEETS["run"]["path"]),
                "svRefine": True,
            },
            "anchorNote": "anchorX 逐帧取头部区域水平中心；anchorY 逐帧取轮廓最低点（脚底）",
            "bands": [
                {
                    "index": bi,
                    "y": [band_top[bi], band_bottom[bi]],
                    "anchorY": round(band_bottom[bi] * s, 2),
                    "frames": sum(1 for fr in frames if fr["band"] == bi),
                }
                for bi in sorted(band_bottom)
            ],
            "frames": frames,
        }
        with open(os.path.join(act_dir, f"{act}.json"), "w", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False, indent=2)
        if not args.apply:
            sss.make_verify(frames, act_dir, act)
        print(f"[OK] {act}: wrote {len(frames)} frames (scale x{s:.3f}) -> {act_dir}")

    build_combined_sheet_preview(outdir, os.path.join(SCRATCH_DIR, "maid_final_all_preview.png"))


if __name__ == "__main__":
    main()

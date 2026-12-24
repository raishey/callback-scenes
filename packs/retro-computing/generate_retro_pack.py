#!/usr/bin/env python3
# Copyright (c) 2026 Steve Hebert
# SPDX-License-Identifier: MIT
"""Build the Retro Computing ambience pack.

Takes the 8 user-selected 3:4 (864x1152) retro computing concept images,
scales each to 1536x2048 (Lanczos), centers it on a 2048x2048 canvas and
extends the left/right edges (mirrored, softly blurred, fading to the edge
colour) so the side strips blend seamlessly during parallax/carousel swipes
while the full 3:4 artwork shows uncropped on the 480x640 Callback 8020.

Usage: python3 generate_retro_pack.py [SOURCE_DIR]
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.abspath(__file__))
AMB_DIR = os.path.join(ROOT, "ambiences")
SRC_DIR = sys.argv[1] if len(sys.argv) > 1 else "/workspace/retro-theme-concepts"
SIZE = 2048
SAFE_W = 1536
SIDE = (SIZE - SAFE_W) // 2          # 256
TS = "2026-12-23T18:40:00"

THEMES = [
    dict(slug="nextcube-slate", displayName="NeXTcube Slate", src="04-nextcube-slate.png", hl="#38C6D9"),
    dict(slug="sgi-indigo-irix", displayName="SGI Indigo IRIX", src="05-sgi-indigo-irix.png", hl="#00C8B8"),
    dict(slug="zx-spectrum-8bit", displayName="ZX Spectrum 8-Bit", src="06-zx-spectrum-ribbon.png", hl="#FF3B30"),
    dict(slug="bebox-midnight", displayName="BeOS BeBox Midnight", src="07-bebox-midnight.png", hl="#FFCC00"),
    dict(slug="sun-sparc-violet", displayName="Sun SPARCstation Violet", src="08-sun-sparc-violet.png", hl="#A86BFF"),
    dict(slug="atari-falcon-studio", displayName="Atari Falcon Studio", src="09-atari-falcon-studio.png", hl="#00E5A0"),
    dict(slug="pc98-midnight-vector", displayName="PC-98 Midnight Vector", src="11-pc98-midnight-vector.png", hl="#FF3EB5"),
    dict(slug="pdp11-front-panel", displayName="PDP-11 Front Panel", src="12-pdp11-front-panel.png", hl="#FF5A1F"),
]


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def hx(c):
    return "#FF" + "".join(f"{int(round(float(v))):02X}" for v in np.clip(c, 0, 255))


def extend_sides(art):
    """art: float32 HxWx3 of size SAFE_W x SIZE. Returns 2048x2048."""
    h, w, _ = art.shape
    out = np.zeros((h, SIZE, 3), dtype=np.float32)
    out[:, SIDE:SIDE + w] = art
    # mirror the inner strip outward
    left_m = art[:, :SIDE][:, ::-1]
    right_m = art[:, w - SIDE:][:, ::-1]
    # blur the mirrored strips (keeps texture but softens detail)
    def blur(a, r):
        return np.asarray(Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8)).filter(
            ImageFilter.GaussianBlur(r)), dtype=np.float32)
    left_b = blur(left_m, 18)
    right_b = blur(right_m, 18)
    # distance from the seam: 0 at the seam, 1 at the outer edge
    t = (np.arange(SIDE, dtype=np.float32) + 1) / SIDE      # for left strip stored outer->seam? handle below
    # left strip columns 0..SIDE-1: column SIDE-1 is adjacent to the seam
    dl = (SIDE - 1 - np.arange(SIDE, dtype=np.float32)) / (SIDE - 1)   # 1 at outer edge, 0 at seam
    dr = np.arange(SIDE, dtype=np.float32) / (SIDE - 1)                 # 0 at seam, 1 at outer edge
    # average edge colour of the outer-most mirrored columns
    left_edge_col = left_m[:, :24].mean(axis=1, keepdims=True)
    right_edge_col = right_m[:, -24:].mean(axis=1, keepdims=True)
    # smooth the edge colour vertically a bit
    def vsmooth(col, r=40):
        im = Image.fromarray(np.clip(np.repeat(col, 8, axis=1) + 0.5, 0, 255).astype(np.uint8))
        return np.asarray(im.filter(ImageFilter.GaussianBlur(r)), dtype=np.float32)[:, :1]
    left_edge_col = vsmooth(left_edge_col)
    right_edge_col = vsmooth(right_edge_col)
    for name, m, b, d, col in (("L", left_m, left_b, dl, left_edge_col),
                               ("R", right_m, right_b, dr, right_edge_col)):
        # near the seam keep the mirrored pixels unblurred so texture is continuous,
        # then blend toward the blurred version, then fade to the edge colour outward
        wb = np.clip(d / 0.35, 0, 1)[None, :, None]
        strip = m * (1 - wb) + b * wb
        wf = np.clip((d - 0.25) / 0.75, 0, 1)
        wf = (wf * wf * (3 - 2 * wf))[None, :, None] * 0.85
        strip = strip * (1 - wf) + col * wf
        if name == "L":
            out[:, :SIDE] = strip
        else:
            out[:, SIDE + w:] = strip
    return out


def derive(hl, art):
    h = rgb(hl)
    secondary = h * 0.72
    lum = art.mean(axis=2)
    dark = art.reshape(-1, 3)[lum.reshape(-1) < np.percentile(lum, 25)].mean(axis=0)
    overlay = dark * 0.55
    dimmer = h * 0.28 + overlay * 0.72
    bg = h * 0.42 + overlay * 0.58
    glow = h * 0.55 + overlay * 0.45
    return dict(secondaryHighlightColor=hx(secondary), highlightBackgroundColor=hx(bg),
                highlightDimmerColor=hx(dimmer), overlayBackgroundColor=hx(overlay),
                backgroundGlowColor=hx(glow))


def main():
    os.makedirs(AMB_DIR, exist_ok=True)
    for t in THEMES:
        slug = t["slug"]
        src = Image.open(os.path.join(SRC_DIR, t["src"])).convert("RGB")
        assert abs(src.size[0] / src.size[1] - 0.75) < 0.002, (slug, src.size)
        art_img = src.resize((SAFE_W, SIZE), Image.LANCZOS)
        art = np.asarray(art_img, dtype=np.float32)
        full = extend_sides(art)
        d = os.path.join(AMB_DIR, slug)
        os.makedirs(os.path.join(d, "images"), exist_ok=True)
        Image.fromarray(np.clip(full + 0.5, 0, 255).astype(np.uint8), "RGB").save(
            os.path.join(d, "images", f"{slug}.jpg"), "JPEG", quality=92,
            subsampling=0, optimize=True)
        colors = derive(t["hl"], art)
        meta = {
            "displayName": t["displayName"],
            "wallpaper": f"{slug}.jpg",
            "primaryColor": "#FFFFFFFF",
            "secondaryColor": "#B0FFFFFF",
            "highlightColor": "#FF" + t["hl"].lstrip("#").upper(),
            "secondaryHighlightColor": colors["secondaryHighlightColor"],
            "highlightBackgroundColor": colors["highlightBackgroundColor"],
            "highlightDimmerColor": colors["highlightDimmerColor"],
            "overlayBackgroundColor": colors["overlayBackgroundColor"],
            "backgroundGlowColor": colors["backgroundGlowColor"],
            "colorScheme": "lightondark",
            "favorite": True,
            "version": 3,
            "timestamp": TS,
        }
        with open(os.path.join(d, f"{slug}.ambience"), "w", encoding="utf-8") as f:
            json.dump(meta, f, indent=4, ensure_ascii=False)
            f.write("\n")
        print("wrote", slug)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
# Copyright (c) 2026 Steve Hebert
# SPDX-License-Identifier: MIT
"""Generate the starter ambience-commodore-classics pack.

Renders 8 procedural 2048x2048 Commodore nostalgia wallpapers, writes the
Sailfish OS .ambience metadata, builds a 4x2 contact-sheet preview cropped
to the 3:4 (480x640) Callback 8020 safe area, and writes the RPM spec.

Usage: python3 generate_pack.py
"""
import json
import os
import re

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.abspath(__file__))
AMB_DIR = os.path.join(ROOT, "ambiences")
SIZE = 2048
SAFE_W = 1536                      # 3:4 center crop of 2048x2048
SAFE_L = (SIZE - SAFE_W) // 2      # 256
SAFE_R = SAFE_L + SAFE_W           # 1792
TS = "2026-12-23T12:35:00"

FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_REG = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def hexrgb(h):
    h = h.lstrip("#")
    if len(h) == 8:
        h = h[2:]
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def canvas(color):
    return np.ones((SIZE, SIZE, 3), dtype=np.float32) * hexrgb(color)


def yy_xx():
    y = np.arange(SIZE, dtype=np.float32)[:, None]
    x = np.arange(SIZE, dtype=np.float32)[None, :]
    return y, x


def scanlines(img, period=6, strength=0.10, thickness=2, tint=None):
    """Darken (or tint) thin horizontal CRT scanlines."""
    rows = (np.arange(SIZE) % period) < thickness
    mask = rows[:, None, None].astype(np.float32)
    if tint is None:
        return img * (1.0 - strength * mask)
    return img * (1.0 - mask) + (img * (1 - strength) + hexrgb(tint) * strength) * mask


def vignette(img, strength=0.25, power=2.2, cx=SIZE / 2, cy=SIZE / 2,
             radius=1500.0, color="#000000"):
    y, x = yy_xx()
    d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2) / radius
    v = np.clip(d, 0, 1) ** power * strength
    v = v[..., None]
    return img * (1 - v) + hexrgb(color) * v


def bezel(img, inset=70, radius=170, feather=110, strength=0.85):
    """Curved CRT bezel: darken everything outside a rounded rectangle."""
    m = Image.new("L", (SIZE, SIZE), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([inset, inset, SIZE - inset, SIZE - inset], radius=radius, fill=255)
    m = m.filter(ImageFilter.GaussianBlur(feather))
    inside = np.asarray(m, dtype=np.float32)[..., None] / 255.0
    return img * (inside + (1 - inside) * (1 - strength))


def to_image(arr):
    return Image.fromarray(np.clip(arr + 0.5, 0, 255).astype(np.uint8), "RGB")


def lerp(a, b, t):
    return a * (1 - t) + b * t


# --------------------------------------------------------------------------
# 1. C64 BASIC Blue
# --------------------------------------------------------------------------
def c64_basic_blue():
    img = canvas("#6C5EB5")                    # VIC-II border blue
    d = ImageDraw.Draw(im := to_image(img))
    # Classic C64 screen area: generous border, inside the 3:4 safe area
    l, t, r, b = SAFE_L + 120, 170, SAFE_R - 120, SIZE - 170
    d.rectangle([l, t, r, b], fill="#352879")
    img = np.asarray(im, dtype=np.float32).copy()
    img = scanlines(img, period=6, strength=0.09)
    img = vignette(img, strength=0.22, radius=1550)
    im = to_image(img)
    d = ImageDraw.Draw(im)
    # Thin Commodore rainbow accent near the bottom of the screen area
    rainbow = ["#E04040", "#F09030", "#F0E040", "#40C040", "#4080E0", "#9040C0"]
    bw, bh = 420, 10
    x0 = SIZE // 2 - bw // 2
    y0 = b - 110
    sw = bw // len(rainbow)
    for i, c in enumerate(rainbow):
        d.rectangle([x0 + i * sw, y0, x0 + (i + 1) * sw - 1, y0 + bh * len(rainbow) // 2], fill=c)
    # a couple of subtle corner ticks in the border
    tick = "#8A7CCF"
    for (cx, cy, sx, sy) in [(l - 60, t - 60, 1, 1), (r + 60, t - 60, -1, 1),
                            (l - 60, b + 60, 1, -1), (r + 60, b + 60, -1, -1)]:
        d.line([cx, cy, cx + sx * 48, cy], fill=tick, width=6)
        d.line([cx, cy, cx, cy + sy * 48], fill=tick, width=6)
    return im


# --------------------------------------------------------------------------
# 2. C64 PETSCII Night
# --------------------------------------------------------------------------
def draw_diamond(d, cx, cy, s, color, width=5):
    d.polygon_outline = None
    pts = [(cx, cy - s), (cx + s, cy), (cx, cy + s), (cx - s, cy), (cx, cy - s)]
    d.line(pts, fill=color, width=width, joint="curve")


def c64_petscii_night():
    img = canvas("#1B1440")
    img = scanlines(img, period=6, strength=0.08)
    img = vignette(img, strength=0.20, radius=1600)
    im = to_image(img)
    d = ImageDraw.Draw(im)
    purple, cyan = "#6C5EB5", "#70A4B2"
    dim_p, dim_c = "#4A3F86", "#4E7A88"

    # Side motif columns inside the safe-area edges (visible in the 3:4 crop)
    step = 128
    for col_x, mirror in ((SAFE_L + 70, 1), (SAFE_R - 70, -1)):
        for i, y in enumerate(range(150, SIZE - 120, step)):
            if i % 2 == 0:
                draw_diamond(d, col_x, y + step // 2, 34, purple, 6)
            else:
                # diagonal PETSCII strokes  /  or  \  alternating sides
                if (i // 2 + (0 if mirror == 1 else 1)) % 2 == 0:
                    d.line([col_x - 30, y + step // 2 + 30, col_x + 30, y + step // 2 - 30],
                           fill=cyan, width=7)
                else:
                    d.line([col_x - 30, y + step // 2 - 30, col_x + 30, y + step // 2 + 30],
                           fill=cyan, width=7)
    # Outer margin columns (visible on wider/landscape crops), dimmer
    for col_x in (110, SIZE - 110):
        for i, y in enumerate(range(90, SIZE - 60, step)):
            if i % 2 == 0:
                draw_diamond(d, col_x, y + step // 2, 28, dim_p, 5)
            else:
                d.line([col_x - 26, y + step // 2 + 26, col_x + 26, y + step // 2 - 26],
                       fill=dim_c, width=6)

    # Top and bottom motif rows: alternating diamonds and chevrons
    for row_y in (80, SIZE - 80):
        for i, x in enumerate(range(SAFE_L + 180, SAFE_R - 150, step)):
            if i % 2 == 0:
                draw_diamond(d, x, row_y, 28, cyan if i % 4 == 0 else purple, 6)
            else:
                d.line([x - 26, row_y + 24, x, row_y - 22, x + 26, row_y + 24],
                       fill=purple if i % 4 == 1 else cyan, width=6, joint="curve")
    return im


# --------------------------------------------------------------------------
# 3. VIC-20 Cyan Classic
# --------------------------------------------------------------------------
def vic20_cyan_classic():
    img = canvas("#5CD6D6")
    im = to_image(img)
    d = ImageDraw.Draw(im)
    l, t, r, b = SAFE_L + 140, 190, SAFE_R - 140, SIZE - 190
    d.rectangle([l, t, r, b], fill="#F4F4EC")
    img = np.asarray(im, dtype=np.float32).copy()
    # very faint scanlines only over the whole image
    img = scanlines(img, period=6, strength=0.035)
    im = to_image(img)
    d = ImageDraw.Draw(im)
    # compact rainbow stripe (VIC badge colours) near the bottom margin
    rainbow = ["#D83030", "#F08020", "#F0D020", "#30A040", "#2850C8"]
    bw, bh = 300, 14
    x0 = SIZE // 2 - bw // 2
    y0 = b + 78
    sw = bw // len(rainbow)
    for i, c in enumerate(rainbow):
        d.rectangle([x0 + i * sw, y0, x0 + (i + 1) * sw - 1, y0 + bh], fill=c)
    # thin royal-blue hairline framing the screen
    d.rectangle([l - 4, t - 4, r + 4, b + 4], outline="#2E2EC9", width=3)
    return im


# --------------------------------------------------------------------------
# 4. PET Green Phosphor
# --------------------------------------------------------------------------
def pet_phosphor(bg, phos, dim, bezel_strength=0.9):
    img = canvas(bg)
    im = to_image(img)
    d = ImageDraw.Draw(im)
    # minimal PETSCII corner brackets and grid ticks near the edges of the safe area
    L = 150
    w = 8
    m_x = SAFE_L + 90
    m_xr = SAFE_R - 90
    m_t, m_b = 110, SIZE - 110
    corners = [((m_x, m_t), 1, 1), ((m_xr, m_t), -1, 1),
               ((m_x, m_b), 1, -1), ((m_xr, m_b), -1, -1)]
    for (cx, cy), sx, sy in corners:
        d.line([cx, cy + sy * L, cx, cy, cx + sx * L, cy], fill=phos, width=w, joint="curve")
        # inner offset bracket (double-line PETSCII look)
        o = 22
        d.line([cx + sx * o, cy + sy * (L - 30), cx + sx * o, cy + sy * o,
                cx + sx * (L - 30), cy + sy * o], fill=dim, width=5, joint="curve")
    # grid ticks along top/bottom and sides
    tick = 26
    for x in range(m_x + 260, m_xr - 200, 110):
        d.line([x, m_t, x, m_t + tick], fill=dim, width=5)
        d.line([x, m_b - tick, x, m_b], fill=dim, width=5)
    for y in range(m_t + 260, m_b - 200, 110):
        d.line([m_x, y, m_x + tick, y], fill=dim, width=5)
        d.line([m_xr - tick, y, m_xr, y], fill=dim, width=5)
    # bloom: faint glow around bright strokes
    glow = im.filter(ImageFilter.GaussianBlur(10))
    base = np.asarray(im, dtype=np.float32)
    g = np.asarray(glow, dtype=np.float32)
    img = np.clip(base + g * 0.55, 0, 255)
    img = scanlines(img, period=6, strength=0.22, thickness=2)
    img = vignette(img, strength=0.30, radius=1500)
    img = bezel(img, inset=40, radius=200, feather=120, strength=bezel_strength)
    return to_image(img)


def pet_green_phosphor():
    return pet_phosphor("#060B06", "#33FF66", "#1E9940")


# --------------------------------------------------------------------------
# 5. PET White Phosphor
# --------------------------------------------------------------------------
def pet_white_phosphor():
    bg, phos, dim = "#0A0D10", "#E8F4F0", "#7E8E8A"
    img = canvas(bg)
    im = to_image(img)
    d = ImageDraw.Draw(im)
    # crisp phosphor frame accent inside the safe area
    l, t, r, b = SAFE_L + 90, 110, SAFE_R - 90, SIZE - 110
    d.rectangle([l, t, r, b], outline=phos, width=6)
    d.rectangle([l + 20, t + 20, r - 20, b - 20], outline=dim, width=3)
    # short corner emphasis
    L = 90
    for (cx, cy, sx, sy) in [(l, t, 1, 1), (r, t, -1, 1), (l, b, 1, -1), (r, b, -1, -1)]:
        d.line([cx, cy + sy * L, cx, cy, cx + sx * L, cy], fill=phos, width=14, joint="curve")
    glow = im.filter(ImageFilter.GaussianBlur(12))
    img = np.clip(np.asarray(im, dtype=np.float32) + np.asarray(glow, dtype=np.float32) * 0.45, 0, 255)
    img = scanlines(img, period=6, strength=0.18, thickness=2)
    img = vignette(img, strength=0.28, radius=1500)
    img = bezel(img, inset=40, radius=200, feather=120, strength=0.85)
    return to_image(img)


# --------------------------------------------------------------------------
# 6. Amiga Workbench 1.3
# --------------------------------------------------------------------------
def amiga_workbench_13():
    img = canvas("#0055AA")
    im = to_image(img)
    d = ImageDraw.Draw(im)
    # subtle retro pixel grid
    grid = "#0A63BD"
    for x in range(0, SIZE, 64):
        d.line([x, 0, x, SIZE], fill=grid, width=2)
    for y in range(0, SIZE, 64):
        d.line([0, y, SIZE, y], fill=grid, width=2)

    # Workbench 1.3 screen title bar across the top
    bar_h = 96
    top = 60
    d.rectangle([0, top, SIZE, top + bar_h], fill="#FFFFFF")
    d.rectangle([0, top + bar_h, SIZE, top + bar_h + 8], fill="#000000")
    # title-bar depth gadget (right)
    gx1 = SAFE_R - 30
    gx0 = gx1 - 84
    gy0, gy1 = top + 14, top + bar_h - 14
    d.rectangle([gx0, gy0, gx1, gy1], outline="#000000", width=5)
    d.rectangle([gx0 + 22, gy0 + 18, gx1 - 8, gy1 - 8], fill="#FF8800", outline="#000000", width=4)
    d.rectangle([gx0 + 8, gy0 + 8, gx1 - 24, gy1 - 22], outline="#000000", width=4, fill="#FFFFFF")
    # Topaz-style title text as blocky pixel glyphs (no font dependency)
    font = ImageFont.truetype(FONT_BOLD, 58)
    d.text((SAFE_L + 36, top + bar_h // 2), "Workbench 1.3", font=font, fill="#000000", anchor="lm")
    # orange accent stripe under the title bar, inside the safe area
    d.rectangle([SAFE_L + 36, top + bar_h + 30, SAFE_L + 36 + 300, top + bar_h + 44], fill="#FF8800")

    # bottom border accents: black/white/orange bands framing the lower safe edge
    bb = SIZE - 60 - bar_h
    d.rectangle([0, bb - 8, SIZE, bb], fill="#000000")
    d.rectangle([0, bb, SIZE, bb + bar_h], fill="#FFFFFF")
    d.rectangle([SAFE_L + 36, bb + bar_h // 2 - 7, SAFE_R - 36, bb + bar_h // 2 + 7], fill="#FF8800")
    # side window borders (white/black) inside safe edges
    for x0 in (SAFE_L + 24, SAFE_R - 36):
        d.rectangle([x0, top + bar_h + 80, x0 + 12, bb - 80], fill="#FFFFFF")
        d.rectangle([x0 + (16 if x0 < SIZE // 2 else -8), top + bar_h + 80,
                     x0 + (20 if x0 < SIZE // 2 else -4), bb - 80], fill="#000000")

    img = np.asarray(im, dtype=np.float32).copy()
    img = vignette(img, strength=0.18, radius=1600)
    return to_image(img)


# --------------------------------------------------------------------------
# 7. Amiga Copper Bars
# --------------------------------------------------------------------------
def copper_bar(rows, base, half_h):
    """Return an (n,3) array of copper colours with metallic shading across the bar."""
    n = len(rows)
    t = np.linspace(-1, 1, n, dtype=np.float32)
    # metallic profile: dark edges, bright core, small specular line
    shade = 0.25 + 0.75 * np.clip(np.cos(t * np.pi / 2), 0, 1) ** 1.6
    spec = np.exp(-((t + 0.25) ** 2) / 0.01) * 0.35
    col = hexrgb(base)[None, :] * shade[:, None] + 255.0 * spec[:, None]
    return np.clip(col, 0, 255)


def amiga_copper_bars():
    center = hexrgb("#120C2E")
    img = np.ones((SIZE, SIZE, 3), dtype=np.float32) * center
    bars = [  # (center_y, half_height, colour)
        (150, 70, "#FFB030"), (310, 60, "#E02020"), (460, 52, "#D020A0"), (600, 44, "#20D0E0"),
        (SIZE - 150, 70, "#FFB030"), (SIZE - 310, 60, "#E02020"),
        (SIZE - 460, 52, "#D020A0"), (SIZE - 600, 44, "#20D0E0"),
    ]
    for cy, hh, col in bars:
        ys = np.arange(cy - hh, cy + hh + 1)
        cols = copper_bar(ys, col, hh)
        # fade the bar into the background near its edges
        t = np.abs(ys - cy) / hh
        alpha = np.clip(1 - t ** 4, 0, 1)[:, None]
        img[ys, :, :] = img[ys, :, :] * (1 - alpha[..., None]) + cols[:, None, :] * alpha[..., None]
    # smooth fade of the bar zones into the dark indigo centre
    y = np.arange(SIZE, dtype=np.float32)
    keep_top = np.clip((760 - y) / 140.0, 0, 1)
    keep_bot = np.clip((y - (SIZE - 760)) / 140.0, 0, 1)
    keep = np.maximum(keep_top, keep_bot)[:, None, None]
    img = img * keep + center[None, None, :] * (1 - keep)
    img = scanlines(img, period=6, strength=0.05)
    img = vignette(img, strength=0.22, radius=1600)
    return to_image(img)


# --------------------------------------------------------------------------
# 8. Amiga Boing Grid
# --------------------------------------------------------------------------
def amiga_boing_grid():
    bg = hexrgb("#240F33")
    img = np.ones((SIZE, SIZE, 3), dtype=np.float32) * bg
    im = to_image(img)
    d = ImageDraw.Draw(im)
    horizon = 1180
    vp = (SIZE // 2, horizon)
    grid = "#8A3FA8"
    grid_dim = "#5E2B78"
    # perspective floor: lines radiating from the vanishing point
    for k in range(-16, 17):
        xb = SIZE // 2 + k * 190
        d.line([vp[0], vp[1], xb, SIZE + 200], fill=grid if k % 2 == 0 else grid_dim, width=4)
    # horizontal floor lines, spacing grows toward the viewer
    yy = horizon
    gap = 6.0
    while yy < SIZE:
        yy += gap
        gap *= 1.28
        d.line([0, yy, SIZE, yy], fill=grid, width=4)
    # faint upper grid (ceiling) mirrored, dimmer
    for k in range(-16, 17, 2):
        xb = SIZE // 2 + k * 190
        d.line([vp[0], vp[1], xb, -200], fill="#3A1A4F", width=3)
    yy = horizon
    gap = 6.0
    while yy > 0:
        yy -= gap
        gap *= 1.28
        d.line([0, yy, SIZE, yy], fill="#3A1A4F", width=3)

    # Boing-inspired red/white checkered sphere in the lower third
    R = 300
    cx, cy = SIZE // 2, 1560
    # shadow on the floor
    sh = Image.new("L", (SIZE, SIZE), 0)
    sd = ImageDraw.Draw(sh)
    sd.ellipse([cx - R * 1.15, cy + R * 0.78, cx + R * 1.25, cy + R * 1.12], fill=150)
    sh = sh.filter(ImageFilter.GaussianBlur(28))
    base = np.asarray(im, dtype=np.float32)
    shm = np.asarray(sh, dtype=np.float32)[..., None] / 255.0
    base = base * (1 - shm * 0.75)

    y, x = yy_xx()
    nx = (x - cx) / R
    ny = (y - cy) / R
    r2 = nx ** 2 + ny ** 2
    inside = r2 <= 1.0
    nz = np.sqrt(np.clip(1 - r2, 0, 1))
    # rotate the sphere slightly for a dynamic Boing look
    ang = np.deg2rad(-18)
    rx = nx * np.cos(ang) - ny * np.sin(ang)
    ry = nx * np.sin(ang) + ny * np.cos(ang)
    lon = np.arctan2(rx, nz)
    lat = np.arcsin(np.clip(ry, -1, 1))
    n_lon, n_lat = 8, 6
    chk = (np.floor(lon / (np.pi / n_lon)) + np.floor(lat / (np.pi / n_lat))).astype(int) % 2
    red = hexrgb("#E02020")
    white = hexrgb("#F4F4F4")
    col = np.where(chk[..., None] == 0, red[None, None, :], white[None, None, :])
    # lighting from upper left
    lx, ly, lz = -0.45, -0.55, 0.70
    ln = np.sqrt(lx * lx + ly * ly + lz * lz)
    diff = np.clip((nx * lx + ny * ly + nz * lz) / ln, 0, 1)
    shade = 0.35 + 0.65 * diff
    spec = np.clip(diff, 0, 1) ** 40 * 0.6
    # rim darkening
    shade *= 0.55 + 0.45 * nz ** 0.5
    sphere = np.clip(col * shade[..., None] + 255.0 * spec[..., None], 0, 255)
    # antialiased mask
    dist = np.sqrt(r2) * R
    aa = np.clip(R - dist + 0.5, 0, 1)[..., None]
    base = base * (1 - aa) + sphere * aa

    # smooth dark upper-center vignette for menu readability
    yc = np.arange(SIZE, dtype=np.float32)[:, None]
    xc = np.arange(SIZE, dtype=np.float32)[None, :]
    top_dark = np.clip((1250 - yc) / 900.0, 0, 1) ** 1.2 * 0.55
    rad = np.sqrt(((xc - SIZE / 2) / 1100.0) ** 2 + ((yc - 650) / 900.0) ** 2)
    center_dark = np.clip(1 - rad, 0, 1) * 0.35
    dark = np.clip(top_dark + center_dark, 0, 0.8)[..., None]
    base = base * (1 - dark) + hexrgb("#160A20") * dark
    base = vignette(base, strength=0.25, radius=1600)
    return to_image(base)


# --------------------------------------------------------------------------
# Metadata
# --------------------------------------------------------------------------
LOD_TEXT = {"primaryColor": "#FFFFFFFF", "secondaryColor": "#B0FFFFFF"}
THEMES = [
    dict(slug="c64-basic-blue", displayName="C64 BASIC Blue", render=c64_basic_blue,
         colorScheme="lightondark", primaryColor="#FFFFFFFF", secondaryColor="#B0FFFFFF",
         highlightColor="#FF7869C4", secondaryHighlightColor="#FF6C5EB5",
         highlightBackgroundColor="#FF2A2060", highlightDimmerColor="#FF1C1540",
         overlayBackgroundColor="#FF20184D", backgroundGlowColor="#FF40318D"),
    dict(slug="c64-petscii-night", displayName="C64 PETSCII Night", render=c64_petscii_night,
         colorScheme="lightondark", primaryColor="#FFFFFFFF", secondaryColor="#B0FFFFFF",
         highlightColor="#FF70A4B2", secondaryHighlightColor="#FF6C5EB5",
         highlightBackgroundColor="#FF243B48", highlightDimmerColor="#FF16262F",
         overlayBackgroundColor="#FF120D2E", backgroundGlowColor="#FF3A2F78"),
    dict(slug="vic20-cyan-classic", displayName="VIC-20 Cyan Classic", render=vic20_cyan_classic,
         colorScheme="darkonlight", primaryColor="#FF16166B", secondaryColor="#B016166B",
         highlightColor="#FF0099A8", secondaryHighlightColor="#FF007A86",
         highlightBackgroundColor="#FFCDEFEF", highlightDimmerColor="#FFA9E0E0",
         overlayBackgroundColor="#FFEAF7F7", backgroundGlowColor="#FF5CD6D6"),
    dict(slug="pet-green-phosphor", displayName="PET Green Phosphor", render=pet_green_phosphor,
         colorScheme="lightondark", primaryColor="#FFE8FFE8", secondaryColor="#B099E6AA",
         highlightColor="#FF33FF66", secondaryHighlightColor="#FF22B84C",
         highlightBackgroundColor="#FF0F4D20", highlightDimmerColor="#FF0A3315",
         overlayBackgroundColor="#FF050D07", backgroundGlowColor="#FF1A8035"),
    dict(slug="pet-white-phosphor", displayName="PET White Phosphor", render=pet_white_phosphor,
         colorScheme="lightondark", primaryColor="#FFE8F4F0", secondaryColor="#B0B8C8C4",
         highlightColor="#FFE8F4F0", secondaryHighlightColor="#FFB8C8C4",
         highlightBackgroundColor="#FF2A3336", highlightDimmerColor="#FF1A2022",
         overlayBackgroundColor="#FF0A0D10", backgroundGlowColor="#FF4A5A58"),
    dict(slug="amiga-workbench-13", displayName="Amiga Workbench 1.3", render=amiga_workbench_13,
         colorScheme="lightondark", primaryColor="#FFFFFFFF", secondaryColor="#B0FFFFFF",
         highlightColor="#FFFF8800", secondaryHighlightColor="#FFCC6D00",
         highlightBackgroundColor="#FF003E7A", highlightDimmerColor="#FF002B55",
         overlayBackgroundColor="#FF002B55", backgroundGlowColor="#FF0055AA"),
    dict(slug="amiga-copper-bars", displayName="Amiga Copper Bars", render=amiga_copper_bars,
         colorScheme="lightondark", primaryColor="#FFFFFFFF", secondaryColor="#B0FFFFFF",
         highlightColor="#FFFFB030", secondaryHighlightColor="#FFD020A0",
         highlightBackgroundColor="#FF3A2040", highlightDimmerColor="#FF22142A",
         overlayBackgroundColor="#FF120C2E", backgroundGlowColor="#FF5A2A6E"),
    dict(slug="amiga-boing-grid", displayName="Amiga Boing Grid", render=amiga_boing_grid,
         colorScheme="lightondark", primaryColor="#FFFFFFFF", secondaryColor="#B0FFFFFF",
         highlightColor="#FFE03030", secondaryHighlightColor="#FF8A3FA8",
         highlightBackgroundColor="#FF3A1848", highlightDimmerColor="#FF26102F",
         overlayBackgroundColor="#FF1C0B28", backgroundGlowColor="#FF8A3FA8"),
]

KEYS = ["displayName", "wallpaper", "primaryColor", "secondaryColor", "highlightColor",
        "secondaryHighlightColor", "highlightBackgroundColor", "highlightDimmerColor",
        "overlayBackgroundColor", "backgroundGlowColor", "colorScheme", "favorite",
        "version", "timestamp"]
TONE_KEYS = ["ringerVolume", "ringerToneFile", "messageToneFile", "mailToneFile",
             "internetCallToneFile", "chatToneFile", "calendarToneFile", "clockAlarmToneFile"]
HEX = re.compile(r"^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$")


def write_themes():
    for t in THEMES:
        slug = t["slug"]
        d = os.path.join(AMB_DIR, slug)
        os.makedirs(os.path.join(d, "images"), exist_ok=True)
        img = t["render"]().convert("RGB")
        assert img.size == (SIZE, SIZE), (slug, img.size)
        img.save(os.path.join(d, "images", f"{slug}.jpg"), "JPEG", quality=92,
                 subsampling=0, optimize=True)
        meta = {
            "displayName": t["displayName"],
            "wallpaper": f"{slug}.jpg",
            "primaryColor": t["primaryColor"],
            "secondaryColor": t["secondaryColor"],
            "highlightColor": t["highlightColor"],
            "secondaryHighlightColor": t["secondaryHighlightColor"],
            "highlightBackgroundColor": t["highlightBackgroundColor"],
            "highlightDimmerColor": t["highlightDimmerColor"],
            "overlayBackgroundColor": t["overlayBackgroundColor"],
            "backgroundGlowColor": t["backgroundGlowColor"],
            "colorScheme": t["colorScheme"],
            "favorite": True,
            "version": 3,
            "timestamp": TS,
        }
        with open(os.path.join(d, f"{slug}.ambience"), "w", encoding="utf-8") as f:
            json.dump(meta, f, indent=4, ensure_ascii=False)
            f.write("\n")


def validate():
    ok = True
    for t in THEMES:
        slug = t["slug"]
        d = os.path.join(AMB_DIR, slug)
        mp = os.path.join(d, f"{slug}.ambience")
        with open(mp, "rb") as f:
            raw = f.read()
        meta = json.loads(raw.decode("utf-8"))
        problems = []
        if list(meta.keys()) != KEYS:
            problems.append(f"keys differ: {list(meta.keys())}")
        for k in TONE_KEYS:
            if k in meta:
                problems.append(f"tone key present: {k}")
        for k, v in meta.items():
            if k.endswith("Color") and not HEX.match(v):
                problems.append(f"bad color {k}={v}")
        if meta["colorScheme"] not in ("lightondark", "darkonlight"):
            problems.append("bad colorScheme")
        if meta["favorite"] is not True or meta["version"] != 3 or meta["timestamp"] != TS:
            problems.append("favorite/version/timestamp mismatch")
        ip = os.path.join(d, "images", meta["wallpaper"])
        with Image.open(ip) as im:
            if im.size != (SIZE, SIZE) or im.mode != "RGB" or im.format != "JPEG":
                problems.append(f"image {im.size} {im.mode} {im.format}")
            size = im.size
        status = "OK" if not problems else "FAIL " + "; ".join(problems)
        ok &= not problems
        print(f"  {slug:22s} json valid, image {size[0]}x{size[1]}  {status}")
    return ok


def contact_sheet(path):
    cols, rows = 4, 2
    tw, th = 390, 520           # 3:4 preview
    gap_x, gap_y = 36, 40
    margin = 44
    label_h = 112
    header_h = 96
    W = margin * 2 + cols * tw + (cols - 1) * gap_x
    H = margin * 2 + header_h + rows * (th + label_h) + (rows - 1) * gap_y
    sheet = Image.new("RGB", (W, H), "#1C1C22")
    d = ImageDraw.Draw(sheet)
    f_title = ImageFont.truetype(FONT_BOLD, 44)
    f_name = ImageFont.truetype(FONT_BOLD, 30)
    f_tag = ImageFont.truetype(FONT_REG, 24)
    d.text((margin, margin + 10), "Commodore Classics  ·  Sailfish OS ambience pack for Callback 8020",
           font=f_title, fill="#F0F0F4", anchor="la")
    for i, t in enumerate(THEMES):
        slug = t["slug"]
        with Image.open(os.path.join(AMB_DIR, slug, "images", f"{slug}.jpg")) as im:
            crop = im.convert("RGB").crop((SAFE_L, 0, SAFE_R, SIZE)).resize((tw, th), Image.LANCZOS)
        c, r = i % cols, i // cols
        x = margin + c * (tw + gap_x)
        y = margin + header_h + r * (th + label_h + gap_y)
        sheet.paste(crop, (x, y))
        d.rectangle([x - 1, y - 1, x + tw, y + th], outline="#55555F", width=2)
        ly = y + th + 16
        d.text((x, ly), t["displayName"], font=f_name, fill="#FFFFFF", anchor="la")
        # highlight swatch + scheme tag
        sw = 30
        sy = ly + 48
        hc = "#" + t["highlightColor"][3:]
        d.rounded_rectangle([x, sy, x + sw, sy + sw], radius=6, fill=hc, outline="#8A8A96", width=2)
        d.text((x + sw + 12, sy + sw // 2), f"{hc.upper()}   ·   {t['colorScheme']}",
               font=f_tag, fill="#C8C8D2", anchor="lm")
    sheet.save(path, "PNG", optimize=True)
    return sheet.size


SPEC = """Name:       ambience-commodore-classics
Version:    1.0.0
Release:    1
Summary:    Commodore Classics ambience pack for Sailfish OS (Callback 8020)
License:    CC-BY-SA-4.0
BuildArch:  noarch

%description
Eight nostalgic Sailfish OS ambiences inspired by classic Commodore
computers: C64 BASIC Blue, C64 PETSCII Night, VIC-20 Cyan Classic,
PET Green Phosphor, PET White Phosphor, Amiga Workbench 1.3,
Amiga Copper Bars and Amiga Boing Grid. Backgrounds are 2048x2048 and
composed for the Commodore Callback 8020's 480x640 portrait display.

%install
install -d %{buildroot}/usr/share/ambience
cp -a %{_sourcedir}/ambiences/* %{buildroot}/usr/share/ambience/
find %{buildroot}/usr/share/ambience -type d -exec chmod 755 {} +
find %{buildroot}/usr/share/ambience -type f -exec chmod 644 {} +

%post
systemctl-user restart ambienced.service || :

%postun
systemctl-user restart ambienced.service || :

%files
%defattr(-,root,root,-)
/usr/share/ambience/*
"""


def main():
    write_themes()
    print("Validation:")
    ok = validate()
    size = contact_sheet(os.path.join(ROOT, "preview-sheet.png"))
    print(f"preview-sheet.png {size[0]}x{size[1]}")
    with open(os.path.join(ROOT, "ambience-commodore-classics.spec"), "w") as f:
        f.write(SPEC)
    print("spec written")
    raise SystemExit(0 if ok else 1)


if __name__ == "__main__":
    main()

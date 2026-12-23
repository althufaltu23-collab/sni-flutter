#!/usr/bin/env python3
"""Generate the illustrated dish placeholders (one per menu category).

These are drawings, not photographs: they stand in for a dish until the owner
uploads a real photo, so the site never presents stock photography as its own.

Run: python3 tools/make_dish_art.py
"""
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "public" / "assets" / "img" / "dishes"
W, H = 480, 300

GOLD = "#c19a4b"
GOLD_LIGHT = "#e8d5a8"
WINE = "#5b1220"
WINE_DEEP = "#400b16"
CREAM = "#fdf8ef"
SAND = "#eddfc6"


def frame(inner: str, uid: str) -> str:
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" role="img" aria-label="Illustrated dish placeholder">
  <defs>
    <linearGradient id="bg{uid}" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="{CREAM}"/>
      <stop offset="60%" stop-color="{SAND}"/>
      <stop offset="100%" stop-color="#e0cdaa"/>
    </linearGradient>
    <radialGradient id="glow{uid}" cx="50%" cy="38%" r="60%">
      <stop offset="0%" stop-color="#ffffff" stop-opacity="0.85"/>
      <stop offset="100%" stop-color="#ffffff" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="{W}" height="{H}" fill="url(#bg{uid})"/>
  <ellipse cx="240" cy="120" rx="200" ry="120" fill="url(#glow{uid})"/>
  <g stroke="{WINE}" stroke-opacity="0.10" fill="none" stroke-width="1">
    <circle cx="240" cy="150" r="128"/>
    <circle cx="240" cy="150" r="112"/>
  </g>
{inner}
</svg>
'''


def plate(inner: str) -> str:
    return f'''  <ellipse cx="240" cy="176" rx="126" ry="86" fill="#fffdf9"/>
  <ellipse cx="240" cy="176" rx="126" ry="86" fill="none" stroke="{GOLD}" stroke-width="2.5" stroke-opacity="0.75"/>
  <ellipse cx="240" cy="176" rx="104" ry="68" fill="#fbf3e4" fill-opacity="0.6"/>
{inner}'''


def steam(x: int, y: int, scale: float = 1.0) -> str:
    return (
        f'  <path d="M{x} {y} c 8 -14 20 -12 20 -26 c 0 -10 -8 -12 -6 -22" '
        f'stroke="{GOLD}" stroke-opacity="0.55" stroke-width="3" fill="none" '
        f'stroke-linecap="round" transform="scale({scale})"/>'
    )


ART = {}

# 1. Breakfast - dosa cone, idli and a bowl of sambar
ART["breakfast"] = plate(f'''  <path d="M150 196 L206 118 L232 200 Z" fill="#f2cf87" stroke="{GOLD}" stroke-width="2"/>
  <path d="M168 188 L206 130 L222 192 Z" fill="#f8e2b4" opacity="0.85"/>
  <circle cx="262" cy="164" r="22" fill="#fffdf7" stroke="{GOLD}" stroke-width="2"/>
  <circle cx="262" cy="164" r="12" fill="{CREAM}"/>
  <circle cx="296" cy="186" r="20" fill="#fffdf7" stroke="{GOLD}" stroke-width="2"/>
  <circle cx="296" cy="186" r="10" fill="{CREAM}"/>
  <circle cx="330" cy="164" r="20" fill="#c9762f" opacity="0.85"/>
  <circle cx="330" cy="164" r="12" fill="#a95b1f" opacity="0.7"/>
  {steam(258, 128)}
  {steam(300, 150, 0.8)}''')

# 2. Snacks - three samosas
ART["snacks"] = plate('''  <path d="M186 200 L214 148 L242 200 Z" fill="#e0a54b" stroke="{g}" stroke-width="2"/>
  <path d="M232 208 L262 152 L292 208 Z" fill="#eab567" stroke="{g}" stroke-width="2"/>
  <path d="M278 200 L306 148 L334 200 Z" fill="#e0a54b" stroke="{g}" stroke-width="2"/>
  <path d="M214 148 L214 162" stroke="{w}" stroke-width="2" stroke-opacity="0.35"/>
  <path d="M262 152 L262 168" stroke="{w}" stroke-width="2" stroke-opacity="0.35"/>
  <path d="M306 148 L306 162" stroke="{w}" stroke-width="2" stroke-opacity="0.35"/>
  <circle cx="168" cy="188" r="7" fill="#7c9a4a" opacity="0.7"/>
  <circle cx="350" cy="192" r="7" fill="#7c9a4a" opacity="0.7"/>'''.format(g=GOLD, w=WINE))

# 3. Starters - skewers with kebab pieces
ART["starters"] = plate('''  <g stroke="{g}" stroke-width="3" stroke-linecap="round">
    <line x1="168" y1="200" x2="292" y2="150"/>
    <line x1="188" y1="208" x2="312" y2="158"/>
    <line x1="208" y1="216" x2="332" y2="166"/>
  </g>
  <g fill="#a5462f">
    <rect x="196" y="176" width="26" height="22" rx="6" transform="rotate(-18 209 187)"/>
    <rect x="232" y="160" width="26" height="22" rx="6" transform="rotate(-18 245 171)"/>
    <rect x="216" y="192" width="26" height="22" rx="6" transform="rotate(-18 229 203)"/>
    <rect x="252" y="176" width="26" height="22" rx="6" transform="rotate(-18 265 187)"/>
    <rect x="288" y="160" width="26" height="22" rx="6" transform="rotate(-18 301 171)"/>
  </g>
  <circle cx="186" cy="164" r="9" fill="#8aa552" opacity="0.8"/>
  <circle cx="322" cy="196" r="9" fill="#d9a13a" opacity="0.8"/>'''.format(g=GOLD))

# 4. Chaat - bowl with puris and sprinkles
ART["chaat"] = plate(f'''  <path d="M180 168 h120 a60 60 0 0 1 -120 0 z" fill="#fffdf8" stroke="{GOLD}" stroke-width="2.5"/>
  <path d="M186 176 h108" stroke="{GOLD}" stroke-opacity="0.5" stroke-width="2"/>
  <g fill="#f3d79a" stroke="{GOLD}" stroke-width="1.6">
    <circle cx="206" cy="162" r="15"/>
    <circle cx="240" cy="156" r="17"/>
    <circle cx="274" cy="162" r="15"/>
  </g>
  <g fill="#8aa552" opacity="0.85">
    <circle cx="214" cy="158" r="3"/><circle cx="246" cy="150" r="3"/>
    <circle cx="266" cy="158" r="3"/><circle cx="232" cy="164" r="3"/>
  </g>
  <path d="M196 196 q44 22 88 0" stroke="#c9762f" stroke-width="4" fill="none" stroke-opacity="0.65"/>''')

# 5. Main course - curry bowl with a swirl and coriander
ART["main-course"] = plate(f'''  <path d="M170 168 h140 a70 62 0 0 1 -140 0 z" fill="#fffdf8" stroke="{GOLD}" stroke-width="2.5"/>
  <ellipse cx="240" cy="168" rx="70" ry="20" fill="#c4551f" opacity="0.9"/>
  <ellipse cx="240" cy="168" rx="54" ry="14" fill="#d97a34" opacity="0.85"/>
  <path d="M208 168 q16 -10 32 0 q16 10 32 0" stroke="#f3d79a" stroke-width="3" fill="none" stroke-opacity="0.8"/>
  <circle cx="222" cy="162" r="5" fill="#8aa552"/>
  <circle cx="262" cy="170" r="5" fill="#8aa552"/>
  {steam(228, 132)}
  {steam(268, 140, 0.85)}''')

# 6. Rice and biryani - handi with rice grains and saffron
ART["rice-biryani"] = plate(f'''  <path d="M182 148 q58 -34 116 0 l-10 56 q-48 22 -96 0 z" fill="#e9dcc2" stroke="{GOLD}" stroke-width="2.5"/>
  <ellipse cx="240" cy="148" rx="58" ry="17" fill="#fbf3e4" stroke="{GOLD}" stroke-width="2"/>
  <g fill="#fdfaf2">
    <ellipse cx="216" cy="146" rx="8" ry="4" transform="rotate(-12 216 146)"/>
    <ellipse cx="240" cy="142" rx="8" ry="4" transform="rotate(8 240 142)"/>
    <ellipse cx="264" cy="147" rx="8" ry="4" transform="rotate(-6 264 147)"/>
    <ellipse cx="228" cy="152" rx="8" ry="4" transform="rotate(14 228 152)"/>
    <ellipse cx="254" cy="153" rx="8" ry="4" transform="rotate(-14 254 153)"/>
  </g>
  <path d="M214 140 q10 -12 20 -4" stroke="#d9772f" stroke-width="2.5" fill="none"/>
  <path d="M248 138 q10 -12 20 -4" stroke="#d9772f" stroke-width="2.5" fill="none"/>
  <circle cx="238" cy="146" r="4" fill="#8aa552"/>
  {steam(232, 116)}''')

# 7. Indian breads - stacked rotis
ART["indian-breads"] = plate(f'''  <ellipse cx="216" cy="188" rx="58" ry="26" fill="#f0d6a4" stroke="{GOLD}" stroke-width="2"/>
  <ellipse cx="240" cy="172" rx="58" ry="26" fill="#f6e2bb" stroke="{GOLD}" stroke-width="2"/>
  <ellipse cx="264" cy="156" rx="58" ry="26" fill="#fbf0d6" stroke="{GOLD}" stroke-width="2"/>
  <g fill="#d9a13a" opacity="0.55">
    <circle cx="248" cy="150" r="4"/><circle cx="276" cy="158" r="4"/><circle cx="262" cy="162" r="4"/>
  </g>
  <path d="M212 176 q18 -8 34 -2" stroke="{GOLD}" stroke-width="2" fill="none" stroke-opacity="0.7"/>''')

# 8. Desserts - gulab jamun in a bowl
ART["desserts"] = plate(f'''  <path d="M184 170 h112 a56 56 0 0 1 -112 0 z" fill="#fffdf8" stroke="{GOLD}" stroke-width="2.5"/>
  <ellipse cx="240" cy="170" rx="56" ry="16" fill="#a9673a" opacity="0.5"/>
  <circle cx="218" cy="158" r="17" fill="#8d4a25"/>
  <circle cx="214" cy="152" r="5" fill="#c07a45" opacity="0.8"/>
  <circle cx="258" cy="152" r="17" fill="#8d4a25"/>
  <circle cx="254" cy="146" r="5" fill="#c07a45" opacity="0.8"/>
  <circle cx="240" cy="172" r="15" fill="#9c552b"/>
  <path d="M196 178 q44 16 88 0" stroke="{GOLD}" stroke-width="2.5" fill="none" stroke-opacity="0.6"/>
  <circle cx="282" cy="140" r="4" fill="#7c9a4a" opacity="0.8"/>''')

# 9. Beverages - cup and saucer with steam
ART["beverages"] = plate(f'''  <path d="M196 150 h88 l-10 54 h-68 z" fill="#fffdf8" stroke="{GOLD}" stroke-width="2.5"/>
  <path d="M284 158 q26 4 0 30" stroke="{GOLD}" stroke-width="3" fill="none"/>
  <ellipse cx="240" cy="150" rx="44" ry="12" fill="#6b3a20" opacity="0.85"/>
  <ellipse cx="240" cy="150" rx="30" ry="7" fill="#8a5230" opacity="0.7"/>
  <ellipse cx="240" cy="206" rx="62" ry="12" fill="#f6ecd9" stroke="{GOLD}" stroke-width="2"/>
  {steam(226, 116)}
  {steam(254, 122, 0.9)}''')

# 10. Live food counters - counter with a flame under a pan
ART["live-counters"] = plate(f'''  <rect x="176" y="186" width="128" height="12" rx="6" fill="#e4d4b6" stroke="{GOLD}" stroke-width="2"/>
  <path d="M188 186 q14 -34 52 -34 q38 0 52 34 z" fill="#3f3a38" opacity="0.85"/>
  <ellipse cx="240" cy="152" rx="46" ry="9" fill="#6b625c"/>
  <path d="M232 208 q-14 -18 4 -30 q14 -10 6 -24 q22 10 18 28 q-2 12 -10 18 q14 -4 18 -16 q8 20 -12 30 z" fill="#d9772f"/>
  <path d="M240 204 q-8 -12 2 -20 q8 -6 4 -14 q12 8 8 20 q-4 8 -14 14 z" fill="#f3c05a"/>''')

# 11. Special catering packages - thali with small bowls
ART["packages"] = plate(f'''  <circle cx="240" cy="166" r="66" fill="#fbf3e4" stroke="{GOLD}" stroke-width="2"/>
  <circle cx="214" cy="146" r="15" fill="#c4551f" opacity="0.85"/>
  <circle cx="262" cy="142" r="15" fill="#8aa552" opacity="0.85"/>
  <circle cx="286" cy="176" r="15" fill="#d9a13a" opacity="0.85"/>
  <circle cx="214" cy="192" r="15" fill="#e9dcc2" stroke="{GOLD}" stroke-width="1.6"/>
  <circle cx="258" cy="188" r="15" fill="#fffdf8" stroke="{GOLD}" stroke-width="1.6"/>
  <path d="M232 166 q8 -8 16 0" stroke="{GOLD}" stroke-width="2" fill="none"/>''')

# 12. Custom menu - menu card with a pencil
ART["custom-menu"] = plate(f'''  <rect x="196" y="126" width="80" height="96" rx="8" fill="#fffdf8" stroke="{GOLD}" stroke-width="2.5"/>
  <g stroke="{WINE}" stroke-opacity="0.35" stroke-width="2.5" stroke-linecap="round">
    <line x1="212" y1="150" x2="260" y2="150"/>
    <line x1="212" y1="166" x2="260" y2="166"/>
    <line x1="212" y1="182" x2="244" y2="182"/>
  </g>
  <path d="M292 132 l16 16 -44 52 -20 4 4 -20 z" fill="#e8c37f" stroke="{GOLD}" stroke-width="2"/>
  <path d="M244 200 l20 -4 -16 -16 z" fill="{WINE}" opacity="0.75"/>''')

# 13. Default / custom categories - plate with cutlery
ART["default"] = plate(f'''  <circle cx="240" cy="172" r="34" fill="none" stroke="{GOLD}" stroke-width="2.5" stroke-opacity="0.8"/>
  <path d="M186 148 v56" stroke="{GOLD}" stroke-width="4" stroke-linecap="round"/>
  <path d="M176 148 v22 q0 8 10 8 q10 0 10 -8 v-22" stroke="{GOLD}" stroke-width="3" fill="none" stroke-linecap="round"/>
  <path d="M296 148 v56" stroke="{GOLD}" stroke-width="4" stroke-linecap="round"/>
  <path d="M288 148 q16 6 16 22 q0 8 -8 10" stroke="{GOLD}" stroke-width="3" fill="none" stroke-linecap="round"/>''')

OUT.mkdir(parents=True, exist_ok=True)
for index, (name, inner) in enumerate(sorted(ART.items())):
    svg = frame(inner, str(index))
    (OUT / f"{name}.svg").write_text(svg, encoding="utf-8")
    print("wrote", f"dishes/{name}.svg")
print(f"{len(ART)} illustrations written")

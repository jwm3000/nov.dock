#!/usr/bin/env python3
"""Draws the Downloads stack's file icons for each icon set.

Every file kind is a page like the PDF icon's: a page with its corner folded
and, for most kinds, a band across it in one of the theme's icon colors with
a sign on it in paper. The templates are filled in with the theme's colors by
omarchy-theme-set-icons on every theme switch.

    python3 icons/build.py      # rewrites icons/<set>/nov-dock-<kind>.svg.tpl

The Downloads folder and PDF icons are drawn by hand and left alone.
"""
from pathlib import Path

HERE = Path(__file__).resolve().parent

# kind: (title, band color role or None, description of the sign)
KINDS = {
    "text": ("Text document", None, "a page full of lines of text"),
    "file": ("File", None, "a blank page"),
    "code": ("Source code", "icon_main", "angle brackets and a slash"),
    "data": ("Data file", "icon_orange", "curly braces"),
    "document": ("Document", "icon_main", "DOC in letters"),
    "spreadsheet": ("Spreadsheet", "icon_orange", "a table"),
    "presentation": ("Presentation", "icon_red", "a bar chart"),
    "image": ("Image", "icon_main", "mountains under a sun"),
    "audio": ("Audio", "icon_orange", "two music notes"),
    "video": ("Video", "icon_red", "a play triangle"),
    "archive": ("Archive", "icon_edge", "ZIP in letters"),
    "package": ("Package", "icon_edge", "a closed box"),
    "font": ("Font", "icon_ink", "Aa in letters"),
    "script": ("Script", "icon_ink", "a shell prompt"),
}


# --- Papercraft: soft shapes with a hard shadow, as the PDF icon. ---------

PAGE = "M140 60H318L392 134V428Q392 448 372 448H140Q120 448 120 428V80Q120 60 140 60Z"
FOLD = "M318 60V114Q318 134 338 134H392Z"

# Signs in paper on the band (x 84-428, y 262-396). Strokes are 22 wide.
STROKE = '<g fill="none" stroke="{{ icon_paper }}" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round">%s</g>'
FILL = '<g fill="{{ icon_paper }}">%s</g>'
SIGNS = {
    "code": STROKE % (22, '<path d="M198 294L152 329L198 364"/><path d="M314 294L360 329L314 364"/><path d="M276 288L236 370"/>'),
    "data": STROKE % (20, '<path d="M206 292Q178 292 178 314V318Q178 329 160 329Q178 329 178 340V344Q178 366 206 366"/>'
                          '<path d="M306 292Q334 292 334 314V318Q334 329 352 329Q334 329 334 340V344Q334 366 306 366"/>')
            + FILL % '<circle cx="232" cy="329" r="12"/><circle cx="280" cy="329" r="12"/>',
    "document": STROKE % (22, '<path d="M140 294V366H156Q196 366 196 330Q196 294 156 294Z"/>'
                              '<path d="M259 294Q230 294 230 330Q230 366 259 366Q288 366 288 330Q288 294 259 294Z"/>'
                              '<path d="M374 302Q366 294 352 294Q324 294 324 330Q324 366 352 366Q366 366 374 358"/>'),
    "spreadsheet": STROKE % (14, '<rect x="166" y="290" width="180" height="78" rx="8"/><path d="M166 329H346M226 290V368M286 290V368"/>'),
    "presentation": STROKE % (14, '<rect x="172" y="284" width="168" height="74" rx="8"/><path d="M256 358V378M228 380H284"/>')
                    + FILL % '<rect x="204" y="322" width="20" height="22" rx="4"/><rect x="246" y="308" width="20" height="36" rx="4"/><rect x="288" y="296" width="20" height="48" rx="4"/>',
    "image": FILL % '<path d="M150 376L214 306Q222 298 230 306L262 342L284 320Q292 312 300 320L362 376Z"/><circle cx="318" cy="294" r="18"/>',
    "audio": STROKE % (18, '<path d="M240 356V300L322 284V340"/>')
             + FILL % '<path d="M240 304L322 288V306L240 322Z"/><ellipse cx="220" cy="358" rx="24" ry="19"/><ellipse cx="302" cy="342" rx="24" ry="19"/>',
    "video": FILL % '<path d="M234 298Q234 284 246 291L302 322Q314 329 302 336L246 367Q234 374 234 360Z"/>',
    "archive": STROKE % (22, '<path d="M140 294H196L140 366H196"/><path d="M234 294H284M259 294V366M234 366H284"/>'
                             '<path d="M324 366V294H350Q378 294 378 319Q378 344 350 344H324"/>'),
    "package": STROKE % (16, '<path d="M256 284L310 306V354L256 376L202 354V306Z"/><path d="M202 306L256 328L310 306M256 328V376"/>'),
    "font": STROKE % (22, '<path d="M174 366L208 294L242 366M188 340H228"/><circle cx="296" cy="342" r="24"/><path d="M320 318V366"/>'),
    "script": STROKE % (22, '<path d="M184 300L222 329L184 358"/><path d="M256 362H326"/>'),
}


def papercraft(kind):
    title, band, desc = KINDS[kind]
    out = [f'<path d="{PAGE}" fill="{{{{ icon_shadow }}}}" transform="translate(0 8)"/>',
           f'<path d="{PAGE}" fill="{{{{ icon_paper }}}}"/>',
           f'<path d="{FOLD}" fill="{{{{ icon_ink }}}}" opacity=".45"/>']
    if kind == "text":
        widths = [128, 200, 176, 200, 152, 200, 188, 112]
        lines = [f'<rect x="152" y="{98 + 36 * i}" width="{w}" height="16" rx="8"{"" if i == 0 else " opacity=\".55\""}/>'
                 for i, w in enumerate(widths)]
        out.append('<g fill="{{ icon_ink }}">' + "".join(lines) + "</g>")
    elif kind != "file":
        out.append('<g fill="{{ icon_ink }}">'
                   '<rect x="152" y="98" width="128" height="16" rx="8"/>'
                   '<rect x="152" y="134" width="132" height="16" rx="8" opacity=".55"/>'
                   '<rect x="152" y="170" width="200" height="16" rx="8" opacity=".55"/>'
                   '<rect x="152" y="206" width="168" height="16" rx="8" opacity=".55"/></g>')
        out.append('<rect x="84" y="262" width="344" height="134" rx="20" fill="{{ icon_shadow }}" transform="translate(0 8)"/>')
        out.append(f'<rect x="84" y="262" width="344" height="134" rx="20" fill="{{{{ {band} }}}}"/>')
        out.append(SIGNS[kind])
    body = "\n    ".join(out)
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>{title}</title>
  <desc>A pale page seen from the front with its top corner folded over{", " + desc if band is None else ", a few lines of text, and a band in the theme's colors across it with " + desc + " in paper"}, each piece with a hard shadow, on a transparent background. Drawn by icons/build.py.</desc>
  <g transform="translate(256 256) scale(1.1) translate(-256 -256)">
    {body}
  </g>
</svg>
'''


# --- Arcade: a 16 by 16 grid of 28 unit pixels, as the PDF icon. ----------
# S shadow, P paper, K ink, E edge (the fold), B the band's color.

TOP = [
    "................",
    "...SSSSSSS......",
    "...SPPPPPSES....",
    "...SPKKKPSEES...",
    "...SPPPPPSSSSS..",
    "...SPKKKKKKKPS..",
    "...SPPPPPPPPPS..",
    "...SPKKKKKPPPS..",
]
PAGE_ROW = "...SPPPPPPPPPS.."

# Signs, 12 by 5, in paper on the band's inside (columns 2-13, rows 9-13).
GLYPHS = {
    "code": ["..P....P.P..",
             ".P....P...P.",
             "P.....P....P",
             ".P...P....P.",
             "..P.P....P.."],
    "data": ["..PP....PP..",
             "..P......P..",
             ".P..P..P..P.",
             "..P......P..",
             "..PP....PP.."],
    "document": [".PP..PPP.PPP",
                 ".P.P.P.P.P..",
                 ".P.P.P.P.P..",
                 ".P.P.P.P.P..",
                 ".PP..PPP.PPP"],
    "spreadsheet": [".PPPPPPPPPP.",
                    ".P..P..P..P.",
                    ".PPPPPPPPPP.",
                    ".P..P..P..P.",
                    ".PPPPPPPPPP."],
    "presentation": ["........PP..",
                     ".....PP.PP..",
                     "..PP.PP.PP..",
                     "..PP.PP.PP..",
                     ".PPPPPPPPPP."],
    "image": ["........PP..",
              "...P....PP..",
              "..PPP...P...",
              ".PPPPP.PPP..",
              "PPPPPPPPPPPP"],
    "audio": ["....PPPPPP..",
              "....P....P..",
              "....P....P..",
              "..PPP..PPP..",
              "..PP...PP..."],
    "video": [".....P......",
              ".....PP.....",
              ".....PPP....",
              ".....PP.....",
              ".....P......"],
    "archive": [".PPP.PPP.PPP",
                "...P..P..P.P",
                "..P...P..PPP",
                ".P....P..P..",
                ".PPP.PPP.P.."],
    "package": ["..PPPPPPPP..",
                "..PPPPPPPP..",
                "...P.PP.P...",
                "...P....P...",
                "...PPPPPP..."],
    "font": ["...P........",
             "..P.P...PP..",
             "..PPP..P.P..",
             "..P.P..P.P..",
             "..P.P...PP.."],
    "script": ["..P.........",
               "...P........",
               "....P.......",
               "...P........",
               "..P...PPPP.."],
}


def arcade_grid(kind):
    band = KINDS[kind][1]
    if band is None:
        grid = TOP[:5] if kind == "text" else [r.replace("K", "P") for r in TOP[:5]]
        for row in range(5, 14):
            if kind == "text" and row % 2 == 1:
                width = [7, 8, 6, 8, 5][(row - 5) // 2]
                grid.append("...SP" + "K" * width + "P" * (8 - width) + "S..")
            else:
                grid.append(PAGE_ROW)
        grid.append("...SSSSSSSSSSS..")
        grid.append("................")
        return grid, None
    grid = list(TOP)
    grid.append(".BBBBBBBBBBBBBB.")
    for line in GLYPHS[kind]:
        assert len(line) == 12, (kind, line)
        grid.append(".B" + "".join("P" if c == "P" else "B" for c in line) + "B.")
    grid.append(".BBBBBBBBBBBBBB.")
    grid.append(".SSSSSSSSSSSSSS.")
    return grid, band


def arcade(kind):
    title, band_role, desc = KINDS[kind]
    grid, band = arcade_grid(kind)
    assert len(grid) == 16 and all(len(r) == 16 for r in grid), kind
    roles = {"S": "icon_shadow", "P": "icon_paper", "K": "icon_ink", "E": "icon_edge", "B": band}
    paths = []
    for code in "SBKEP":
        rects = []
        for y, row in enumerate(grid):
            x = 0
            while x < 16:
                if row[x] != code:
                    x += 1
                    continue
                start = x
                while x < 16 and row[x] == code:
                    x += 1
                rects.append(f"M{32 + 28 * start} {32 + 28 * y}h{28 * (x - start)}v28h-{28 * (x - start)}z")
        if rects:
            role = roles[code]
            paths.append(f'  <path fill="{{{{ {role} }}}}" stroke="{{{{ {role} }}}}" d="{"".join(rects)}"/>')
    sign = f", and a band in the theme's colors across it with {desc} in paper-colored pixels" if band else f": {desc}"
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>{title}</title>
  <desc>A page in pixels with its corner folded{sign}. Drawn by icons/build.py.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
{chr(10).join(paths)}
</svg>
'''


if __name__ == "__main__":
    for kind in KINDS:
        (HERE / "papercraft" / f"nov-dock-{kind}.svg.tpl").write_text(papercraft(kind))
        (HERE / "arcade" / f"nov-dock-{kind}.svg.tpl").write_text(arcade(kind))
    print(f"{len(KINDS)} kinds drawn in papercraft and arcade")

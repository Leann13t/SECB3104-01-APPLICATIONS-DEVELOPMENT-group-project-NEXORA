"""Draws the LoraGuide Hunt creatures as kawaii SVG stickers.

Style rules (from kawaii / mascot design guides): round chubby shapes,
big head on a tiny body, simple face (dot eyes with a highlight, blush,
small smile), flat colours, one dark-brown outline weight, and one clear
cultural prop each so every creature has its own silhouette.
"""
import os
import sys

OUT = sys.argv[1]
INK = "#4A3B34"
W = 9  # outline width
BLUSH = "#F28C7A"


def svg(body):
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" '
        'viewBox="0 0 512 512">'
        f'<g stroke-linejoin="round" stroke-linecap="round">{body}</g></svg>'
    )


def shadow(cx=256, cy=462, rx=140, ry=20):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="#000" opacity="0.09"/>'


def s(fill):
    """Filled shape with the standard outline."""
    return f'fill="{fill}" stroke="{INK}" stroke-width="{W}"'


def eye(cx, cy, r=17, white=False):
    ring = (f'<circle cx="{cx}" cy="{cy}" r="{r + 9}" fill="#FFF" stroke="{INK}" stroke-width="5"/>'
            if white else "")
    return (ring + f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="#2E211C"/>'
            f'<circle cx="{cx + r * 0.35}" cy="{cy - r * 0.38}" r="{r * 0.36}" fill="#FFF"/>')


def happy_eye(cx, cy, w=30):
    return (f'<path d="M{cx - w / 2} {cy + 5} Q{cx} {cy - 16} {cx + w / 2} {cy + 5}" '
            f'fill="none" stroke="{INK}" stroke-width="8"/>')


def blush(cx, cy, rx=19, ry=11):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="{BLUSH}" opacity="0.75"/>'


def smile(cx, cy, w=26):
    return (f'<path d="M{cx - w / 2} {cy} Q{cx} {cy + w * 0.55} {cx + w / 2} {cy}" '
            f'fill="none" stroke="{INK}" stroke-width="7"/>')


def face(cx, cy, gap=56, r=17, mouth_dy=30, blush_dy=26, white=False):
    return (eye(cx - gap, cy, r, white) + eye(cx + gap, cy, r, white)
            + blush(cx - gap - 14, cy + blush_dy) + blush(cx + gap + 14, cy + blush_dy)
            + smile(cx, cy + mouth_dy))


def tube(d, fill, width):
    """A thick outlined stroke (trunks, horns, arms)."""
    return (f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{width + 2 * W}"/>'
            f'<path d="{d}" fill="none" stroke="{fill}" stroke-width="{width}"/>')


def sparkle(x, y, r=14, fill="#FFD45C"):
    return (f'<path d="M{x} {y - r} Q{x + r * 0.2} {y - r * 0.2} {x + r} {y} '
            f'Q{x + r * 0.2} {y + r * 0.2} {x} {y + r} Q{x - r * 0.2} {y + r * 0.2} {x - r} {y} '
            f'Q{x - r * 0.2} {y - r * 0.2} {x} {y - r} Z" fill="{fill}"/>')


creatures = {}

# 1. Taiyaki Spirit: fish-shaped waffle cake with red bean filling.
scales = "".join(
    f'<path d="M{x} {y} q16 20 32 0" fill="none" stroke="#B4712A" stroke-width="6"/>'
    for x, y in [(236, 196), (278, 196), (320, 206), (256, 232), (298, 236), (338, 246)]
)
creatures["taiyaki"] = svg(
    shadow(cx=250)
    + f'<path d="M352 256 L462 176 Q486 256 462 336 Z" {s("#D28E34")}/>'
    + '<path d="M392 236 L452 204 M392 276 L452 308" stroke="#B4712A" stroke-width="6"/>'
    + f'<path d="M190 150 Q246 84 316 150" {s("#D28E34")}/>'
    + f'<path d="M190 372 Q236 420 292 372" {s("#D28E34")}/>'
    + f'<ellipse cx="236" cy="262" rx="158" ry="118" {s("#E9A93E")}/>'
    + '<ellipse cx="214" cy="300" rx="104" ry="52" fill="#F5C76C"/>'
    + scales
    + eye(152, 228, 19) + blush(166, 276)
    + f'<path d="M96 274 Q112 294 132 278" fill="none" stroke="{INK}" stroke-width="7"/>'
    + f'<ellipse cx="88" cy="270" rx="14" ry="10" {s("#8E3B3B")}/>'
    + sparkle(120, 120) + sparkle(412, 110, 10)
)

# 2. Lucky Maneki Cat: beckoning paw, red collar, gold bell, sakura fan.
creatures["maneki"] = svg(
    shadow()
    + f'<rect x="108" y="128" width="64" height="168" rx="32" {s("#FFFDF7")}/>'
    + '<ellipse cx="140" cy="146" rx="18" ry="14" fill="#F6B3C3"/>'
    + f'<ellipse cx="256" cy="356" rx="126" ry="104" {s("#FFFDF7")}/>'
    + f'<path d="M168 168 L176 66 L246 124 Z" {s("#FFFDF7")}/>'
    + f'<path d="M344 168 L336 66 L266 124 Z" {s("#FFFDF7")}/>'
    + '<path d="M186 140 L190 96 L222 122 Z M326 140 L322 96 L290 122 Z" fill="#F6B3C3"/>'
    + '<clipPath id="head"><circle cx="256" cy="210" r="106"/></clipPath>'
    + '<circle cx="256" cy="210" r="106" fill="#FFFDF7"/>'
    + '<g clip-path="url(#head)"><ellipse cx="318" cy="128" rx="62" ry="46" fill="#F2A65A"/>'
    + '<ellipse cx="190" cy="120" rx="40" ry="30" fill="#3E3431"/></g>'
    + f'<circle cx="256" cy="210" r="106" fill="none" stroke="{INK}" stroke-width="{W}"/>'
    + '<g clip-path="url(#body)"></g>'
    + '<ellipse cx="300" cy="380" rx="44" ry="34" fill="#F2A65A" opacity="0.9"/>'
    + happy_eye(212, 214) + happy_eye(300, 214)
    + blush(198, 246) + blush(314, 246)
    + '<path d="M248 238 L264 238 L256 248 Z" fill="#F08AA4"/>'
    + f'<path d="M240 256 Q248 266 256 256 Q264 266 272 256" fill="none" stroke="{INK}" stroke-width="6"/>'
    + f'<path d="M150 238 L196 244 M150 262 L196 256 M362 238 L316 244 M362 262 L316 256" stroke="{INK}" stroke-width="4"/>'
    + f'<rect x="170" y="300" width="172" height="26" rx="13" {s("#D93A3A")}/>'
    + f'<circle cx="256" cy="334" r="22" {s("#F5C542")}/>'
    + f'<path d="M244 338 L268 338" stroke="{INK}" stroke-width="5"/>'
    + f'<path d="M352 352 L414 286 Q440 326 408 372 Z" {s("#F7A8C0")}/>'
    + '<path d="M352 352 L424 312 M352 352 L418 344" stroke="#E07A98" stroke-width="5"/>'
    + f'<circle cx="352" cy="356" r="24" {s("#FFFDF7")}/>'
    + sparkle(92, 96) + sparkle(430, 196, 10)
)

# 3. Cowboy Slider: a little burger in a Stetson.
seeds = "".join(f'<ellipse cx="{x}" cy="{y}" rx="7" ry="4" fill="#FFF3D6"/>'
                for x, y in [(196, 222), (236, 204), (280, 206), (318, 226), (214, 262), (300, 264)])
creatures["cowboy_slider"] = svg(
    shadow()
    + f'<rect x="134" y="354" width="244" height="64" rx="32" {s("#E9A84E")}/>'
    + f'<rect x="122" y="318" width="268" height="46" rx="23" {s("#7A4A2E")}/>'
    + f'<path d="M132 318 L380 318 L360 348 L330 326 L300 352 L270 326 L240 352 L210 326 L180 350 L150 326 Z" {s("#F7CE46")}/>'
    + f'<path d="M118 314 Q140 290 162 312 Q186 288 210 312 Q234 288 258 312 Q282 288 306 312 Q330 288 354 312 Q378 288 396 314 Z" {s("#7CC46A")}/>'
    + f'<path d="M136 300 Q136 168 256 166 Q376 168 376 300 Z" {s("#F0B45A")}/>'
    + seeds
    + face(256, 250, gap=48, r=15, mouth_dy=26, blush_dy=22)
    + f'<ellipse cx="256" cy="178" rx="104" ry="20" {s("#8A5530")}/>'
    + f'<path d="M204 178 Q200 110 256 116 Q312 110 308 178 Z" {s("#A8693C")}/>'
    + '<rect x="206" y="150" width="100" height="16" fill="#5A3A22"/>'
    + f'<path d="M232 120 Q256 140 280 120" fill="none" stroke="{INK}" stroke-width="5"/>'
    + sparkle(96, 150) + sparkle(420, 120, 10)
)

# 4. Bao Bao Dumpling: steamed bun peeking from a bamboo steamer.
pleats = "".join(
    f'<path d="M256 180 Q{256 + dx * 0.5} {205} {256 + dx} {226}" fill="none" stroke="#D9CBB6" stroke-width="6"/>'
    for dx in (-70, -36, 0, 36, 70)
)
creatures["bao_bao"] = svg(
    shadow()
    + f'<path d="M148 336 Q144 176 256 170 Q368 176 364 336 Z" {s("#FFF8EE")}/>'
    + pleats
    + f'<circle cx="256" cy="176" r="14" {s("#FFF8EE")}/>'
    + '<circle cx="256" cy="210" r="9" fill="#E2574C"/>'
    + face(256, 270, gap=50, r=16, mouth_dy=28, blush_dy=24)
    + f'<rect x="122" y="322" width="268" height="94" rx="20" {s("#D8B27A")}/>'
    + f'<rect x="112" y="312" width="288" height="30" rx="15" {s("#C99D62")}/>'
    + '<path d="M140 368 L372 368 M140 394 L372 394" stroke="#B88C55" stroke-width="6"/>'
    + '<path d="M180 346 L180 412 M256 346 L256 412 M332 346 L332 412" stroke="#B88C55" stroke-width="5"/>'
    + '<path d="M420 120 Q404 96 420 72 M448 132 Q432 108 448 84" fill="none" stroke="#C9C3BA" stroke-width="8"/>'
    + sparkle(92, 140)
)

# 5. Royal Chang: Thai temple elephant with gold headdress and lotus.
creatures["royal_chang"] = svg(
    shadow()
    + f'<ellipse cx="256" cy="380" rx="112" ry="72" {s("#B4BCCB")}/>'
    + f'<ellipse cx="148" cy="236" rx="78" ry="94" {s("#A3ABBC")}/>'
    + f'<ellipse cx="364" cy="236" rx="78" ry="94" {s("#A3ABBC")}/>'
    + '<ellipse cx="152" cy="240" rx="44" ry="58" fill="#E9B7C2"/>'
    + '<ellipse cx="360" cy="240" rx="44" ry="58" fill="#E9B7C2"/>'
    + f'<circle cx="256" cy="236" r="104" {s("#B4BCCB")}/>'
    + tube("M256 286 Q246 372 292 378 Q324 380 330 352", "#B4BCCB", 40)
    + f'<path d="M206 300 Q196 330 214 344" {s("#FFFDF5")}/>'
    + f'<path d="M306 300 Q316 330 298 344" {s("#FFFDF5")}/>'
    + eye(214, 236, 15) + eye(298, 236, 15)
    + blush(196, 272) + blush(316, 272)
    + f'<path d="M190 162 Q256 104 322 162 L300 186 Q256 164 212 186 Z" {s("#F2C14E")}/>'
    + f'<path d="M256 176 L270 206 L256 230 L242 206 Z" {s("#F2C14E")}/>'
    + f'<circle cx="256" cy="150" r="13" {s("#D9384A")}/>'
    + '<circle cx="216" cy="166" r="6" fill="#D9384A"/><circle cx="296" cy="166" r="6" fill="#D9384A"/>'
    + f'<path d="M330 346 Q314 318 334 300 Q348 322 330 346 Z" {s("#F7A8C0")}/>'
    + f'<path d="M332 346 Q352 316 376 320 Q366 346 332 346 Z" {s("#F7A8C0")}/>'
    + f'<path d="M330 346 Q302 330 296 312 Q322 312 330 346 Z" {s("#F7A8C0")}/>'
    + sparkle(96, 112) + sparkle(430, 120, 10)
)

# 6. Athena Owl: little owl crowned with olive laurels.
chev = "".join(f'<path d="M{x - 10} {y} L{x} {y + 10} L{x + 10} {y}" fill="none" stroke="#C9AE8C" stroke-width="5"/>'
               for x, y in [(236, 326), (276, 326), (256, 352), (226, 376), (286, 376)])
laurel = ""
for i, (x, y, a) in enumerate([(176, 150, -50), (198, 128, -30), (224, 114, -12),
                               (288, 114, 12), (314, 128, 30), (336, 150, 50)]):
    laurel += (f'<ellipse cx="{x}" cy="{y}" rx="20" ry="10" transform="rotate({a} {x} {y})" '
               f'{s("#86B05A")}/>')
creatures["athena_owl"] = svg(
    shadow()
    + f'<path d="M168 150 L186 92 L222 138 Z" {s("#8E6E55")}/>'
    + f'<path d="M344 150 L326 92 L290 138 Z" {s("#8E6E55")}/>'
    + f'<ellipse cx="256" cy="284" rx="134" ry="152" {s("#A9876A")}/>'
    + f'<path d="M128 280 Q104 352 160 404" {s("#8E6E55")}/>'
    + f'<path d="M384 280 Q408 352 352 404" {s("#8E6E55")}/>'
    + '<ellipse cx="256" cy="344" rx="84" ry="86" fill="#EFE1CB"/>'
    + chev
    + f'<circle cx="204" cy="238" r="50" {s("#F6EBDD")}/>'
    + f'<circle cx="308" cy="238" r="50" {s("#F6EBDD")}/>'
    + eye(206, 240, 22) + eye(306, 240, 22)
    + f'<path d="M242 278 L270 278 L256 304 Z" {s("#F0A03C")}/>'
    + blush(168, 290, 16, 10) + blush(344, 290, 16, 10)
    + f'<path d="M220 430 l-8 18 M236 430 l0 20 M276 430 l0 20 M292 430 l8 18" stroke="#F0A03C" stroke-width="9"/>'
    + laurel
    + sparkle(96, 120) + sparkle(424, 170, 10)
)

# 7. Nandi Sentinel: seated temple bull with marigold garland.
garland = "".join(f'<circle cx="{x}" cy="{y}" r="15" {s(c)}/>'
                  for (x, y), c in zip([(168, 300), (196, 322), (226, 336), (256, 340), (286, 336),
                                        (316, 322), (344, 300)],
                                       ["#F59E1B", "#F7C232"] * 4))
creatures["nandi_sentinel"] = svg(
    shadow()
    + f'<ellipse cx="256" cy="376" rx="138" ry="80" {s("#E3DCCF")}/>'
    + f'<path d="M386 380 Q446 380 440 330" fill="none" stroke="{INK}" stroke-width="10"/>'
    + tube("M200 166 Q170 130 190 98", "#8C7F72", 24)
    + tube("M312 166 Q342 130 322 98", "#8C7F72", 24)
    + f'<ellipse cx="150" cy="216" rx="46" ry="22" transform="rotate(-20 150 216)" {s("#E3DCCF")}/>'
    + f'<ellipse cx="362" cy="216" rx="46" ry="22" transform="rotate(20 362 216)" {s("#E3DCCF")}/>'
    + f'<circle cx="256" cy="226" r="98" {s("#EEE8DD")}/>'
    + f'<ellipse cx="256" cy="278" rx="62" ry="38" {s("#D8CDBE")}/>'
    + '<ellipse cx="236" cy="278" rx="8" ry="11" fill="#8C7F72"/><ellipse cx="276" cy="278" rx="8" ry="11" fill="#8C7F72"/>'
    + eye(212, 220, 15) + eye(300, 220, 15)
    + blush(190, 252) + blush(322, 252)
    + '<path d="M256 150 L256 186" stroke="#D9384A" stroke-width="9"/><circle cx="256" cy="196" r="7" fill="#F7C232"/>'
    + garland
    + sparkle(96, 120) + sparkle(424, 140, 10)
)

# 8. Timber Moose: northern forest moose with a plaid scarf.
creatures["timber_moose"] = svg(
    shadow()
    + f'<path d="M86 400 L126 300 L166 400 Z" {s("#5E9E62")}/>'
    + f'<path d="M98 340 L126 262 L154 340 Z" {s("#6FB173")}/>'
    + f'<path d="M206 150 Q150 150 120 96 Q140 104 150 86 Q160 106 176 92 Q178 116 196 104 Q196 128 214 132 Z" {s("#E6C79A")}/>'
    + f'<path d="M306 150 Q362 150 392 96 Q372 104 362 86 Q352 106 336 92 Q334 116 316 104 Q316 128 298 132 Z" {s("#E6C79A")}/>'
    + f'<ellipse cx="256" cy="402" rx="114" ry="56" {s("#7A4E33")}/>'
    + f'<ellipse cx="176" cy="190" rx="36" ry="18" transform="rotate(-25 176 190)" {s("#8B5A3C")}/>'
    + f'<ellipse cx="336" cy="190" rx="36" ry="18" transform="rotate(25 336 190)" {s("#8B5A3C")}/>'
    + f'<ellipse cx="256" cy="250" rx="88" ry="102" {s("#8B5A3C")}/>'
    + f'<ellipse cx="256" cy="312" rx="68" ry="46" {s("#B07A52")}/>'
    + '<ellipse cx="234" cy="312" rx="8" ry="12" fill="#4A3B34"/><ellipse cx="278" cy="312" rx="8" ry="12" fill="#4A3B34"/>'
    + eye(220, 236, 15) + eye(292, 236, 15)
    + blush(200, 270) + blush(312, 270)
    + f'<path d="M168 350 Q256 386 344 350 L340 376 Q256 410 172 376 Z" {s("#D9483B")}/>'
    + f'<path d="M300 372 L322 430 L344 420 L326 366 Z" {s("#D9483B")}/>'
    + '<path d="M206 362 L200 390 M246 372 L244 400 M288 370 L292 398" stroke="#B53327" stroke-width="5"/>'
    + sparkle(420, 120)
)

# 9. Kenyah Hornbill: Borneo rhinoceros hornbill with Dayak swirl.
creatures["kenyah_hornbill"] = svg(
    shadow(cx=240)
    + f'<rect x="196" y="380" width="80" height="70" rx="16" {s("#F4F1EA")}/>'
    + '<rect x="196" y="410" width="80" height="16" fill="#2E2A2B"/>'
    + f'<ellipse cx="236" cy="306" rx="112" ry="118" {s("#2E2A2B")}/>'
    + '<ellipse cx="246" cy="350" rx="64" ry="66" fill="#F4F1EA"/>'
    + '<path d="M150 280 Q170 250 196 270 Q214 290 192 304 Q176 312 170 296" fill="none" stroke="#F4F1EA" stroke-width="6"/>'
    + '<path d="M140 320 Q160 300 182 316" fill="none" stroke="#F4F1EA" stroke-width="6"/>'
    + f'<circle cx="250" cy="190" r="82" {s("#2E2A2B")}/>'
    + f'<path d="M300 172 Q356 112 430 150 Q372 150 312 196 Z" {s("#E25A3A")}/>'
    + f'<path d="M300 186 Q420 168 452 238 Q392 226 300 228 Z" {s("#F3B23A")}/>'
    + f'<path d="M318 206 Q380 200 420 222" fill="none" stroke="{INK}" stroke-width="5"/>'
    + eye(240, 184, 15, white=True)
    + blush(222, 226)
    + sparkle(96, 120) + sparkle(110, 360, 10, "#F3B23A")
)

# 10. Croissant Petit: buttery crescent in a Parisian beret.
lobes = ""
for x, y, rx, ry, a in [(118, 338, 44, 32, 52), (380, 338, 44, 32, -52)] + [
        (158, 302, 58, 44, 36), (354, 302, 58, 44, -36)] + [
        (198, 268, 66, 56, 18), (314, 268, 66, 56, -18)]:
    lobes += f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" transform="rotate({a} {x} {y})" {s("#E9A548")}/>'
creatures["croissant_petit"] = svg(
    shadow()
    + lobes
    + f'<ellipse cx="256" cy="246" rx="84" ry="76" {s("#EDB257")}/>'
    + '<path d="M196 214 Q256 196 316 214" fill="none" stroke="#C98432" stroke-width="6"/>'
    + '<path d="M140 316 Q156 300 170 316 M342 316 Q356 300 372 316 M186 276 Q200 260 214 276 M298 276 Q312 260 326 276" fill="none" stroke="#C98432" stroke-width="6"/>'
    + face(256, 262, gap=40, r=14, mouth_dy=24, blush_dy=20)
    + f'<ellipse cx="250" cy="172" rx="74" ry="26" transform="rotate(-10 250 172)" {s("#2E3E66")}/>'
    + f'<path d="M244 150 L250 128" stroke="{INK}" stroke-width="9"/>'
    + sparkle(96, 150) + sparkle(420, 150, 10)
)

# 11. Johor Tiger: Malayan tiger cub in a Johor-flag scarf.
stripes = ('<g clip-path="url(#tig)">'
           '<path d="M256 134 L246 174 L266 174 Z" fill="#3A2A23"/>'
           '<path d="M226 140 L222 168 L238 164 Z M286 140 L290 168 L274 164 Z" fill="#3A2A23"/>'
           '<path d="M146 230 L190 236 L150 248 Z M146 268 L186 266 L152 282 Z" fill="#3A2A23"/>'
           '<path d="M366 230 L322 236 L362 248 Z M366 268 L326 266 L360 282 Z" fill="#3A2A23"/></g>')
creatures["johor_tiger"] = svg(
    shadow()
    + f'<ellipse cx="256" cy="392" rx="98" ry="66" {s("#F29A3A")}/>'
    + '<ellipse cx="256" cy="406" rx="54" ry="40" fill="#FFF4E6"/>'
    + f'<circle cx="168" cy="146" r="34" {s("#F29A3A")}/>'
    + f'<circle cx="344" cy="146" r="34" {s("#F29A3A")}/>'
    + '<circle cx="168" cy="146" r="16" fill="#F6C7A4"/><circle cx="344" cy="146" r="16" fill="#F6C7A4"/>'
    + '<clipPath id="tig"><circle cx="256" cy="232" r="112"/></clipPath>'
    + f'<circle cx="256" cy="232" r="112" {s("#F29A3A")}/>'
    + stripes
    + f'<ellipse cx="256" cy="282" rx="66" ry="44" fill="#FFF4E6"/>'
    + eye(208, 230, 16) + eye(304, 230, 16)
    + blush(184, 264) + blush(328, 264)
    + f'<path d="M244 262 L268 262 L256 276 Z" fill="#E77F8E" stroke="{INK}" stroke-width="4"/>'
    + f'<path d="M240 286 Q248 296 256 286 Q264 296 272 286" fill="none" stroke="{INK}" stroke-width="6"/>'
    + f'<path d="M166 330 Q256 366 346 330 L342 356 Q256 392 170 356 Z" {s("#1F4FA3")}/>'
    + f'<path d="M298 354 L314 420 L352 408 L332 346 Z" {s("#1F4FA3")}/>'
    + f'<rect x="306" y="366" width="22" height="18" fill="#D9283A"/>'
    + '<path d="M318 370 a6 6 0 1 0 4 10 a5 5 0 1 1 -4 -10 Z" fill="#FFF"/>'
    + sparkle(96, 110) + sparkle(430, 110, 10)
)

os.makedirs(OUT, exist_ok=True)
for name, content in creatures.items():
    with open(os.path.join(OUT, f"{name}.svg"), "w", encoding="utf-8") as f:
        f.write(content)
print("wrote", len(creatures))

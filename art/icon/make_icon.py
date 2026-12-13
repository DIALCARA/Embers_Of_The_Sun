"""Genera los SVG del icono de Embers of the Sun (lienzo adaptable de Android: 432x432, zona visible 72..360).
Uso: python make_icon.py   -> escribe *.svg aquí; luego render.gd los pasa a PNG."""
import math

CX, CY, R = 210, 220, 108

def background():
    return f'''<defs>
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#4a1d10"/><stop offset="0.55" stop-color="#2a120a"/><stop offset="1" stop-color="#140a06"/>
  </linearGradient>
  <radialGradient id="halo" cx="{CX}" cy="{CY}" r="190" gradientUnits="userSpaceOnUse">
    <stop offset="0" stop-color="#ff8a2a" stop-opacity="0.55"/><stop offset="0.6" stop-color="#c8461c" stop-opacity="0.18"/>
    <stop offset="1" stop-color="#c8461c" stop-opacity="0"/>
  </radialGradient>
</defs>
<rect width="432" height="432" fill="url(#sky)"/>
<rect width="432" height="432" fill="url(#halo)"/>
''' + ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#f5ead6" opacity="{o}"/>' for x, y, r, o in
    [(104, 110, 2.2, .5), (318, 98, 1.6, .4), (338, 300, 2, .3), (96, 268, 1.5, .35), (262, 84, 1.3, .35), (130, 330, 1.8, .25)])

def rays():
    out = []
    for i in range(9):  # solo en el lado que aún arde (arriba-derecha)
        a = math.radians(-160 + i * 20)
        r1, r2, w = R - 4, R + (42 if i % 2 == 0 else 26), math.radians(7.5)
        p = [(CX + r1 * math.cos(a - w), CY + r1 * math.sin(a - w)), (CX + r2 * math.cos(a), CY + r2 * math.sin(a)),
             (CX + r1 * math.cos(a + w), CY + r1 * math.sin(a + w))]
        out.append('<path d="M%.1f %.1f L%.1f %.1f L%.1f %.1f Z" fill="#ffb53a" opacity="%.2f"/>' % (*p[0], *p[1], *p[2], 0.9 - abs(i - 4) * 0.12))
    return ''.join(out)

CRACKS = ["M104 236 L136 246 L150 274 L184 280 L200 310 L232 318",
          "M136 246 L146 222",
          "M150 274 L128 298",
          "M184 280 L204 258"]

def sun(mono=False):
    if mono:  # anillo + rayos del lado vivo; el pico va encima
        return f'<circle cx="{CX}" cy="{CY}" r="{R - 8}" fill="none" stroke="#fff" stroke-width="16"/>' + rays().replace('fill="#ffb53a"', 'fill="#fff"')
    return f'''<defs>
  <radialGradient id="core" cx="{CX + 40}" cy="{CY - 45}" r="{R * 1.5}" gradientUnits="userSpaceOnUse">
    <stop offset="0" stop-color="#fff2b8"/><stop offset="0.3" stop-color="#ffc94a"/><stop offset="0.7" stop-color="#f07a22"/><stop offset="1" stop-color="#a8301a"/>
  </radialGradient>
  <radialGradient id="crust" cx="130" cy="312" r="150" gradientUnits="userSpaceOnUse">
    <stop offset="0" stop-color="#1c0d08"/><stop offset="0.8" stop-color="#3a1a0e"/><stop offset="1" stop-color="#6a2a12"/>
  </radialGradient>
  <clipPath id="disk"><circle cx="{CX}" cy="{CY}" r="{R}"/></clipPath>
</defs>
{rays()}
<circle cx="{CX}" cy="{CY}" r="{R}" fill="url(#core)"/>
<g clip-path="url(#disk)">
  <circle cx="130" cy="312" r="150" fill="url(#crust)"/>
  {''.join(f'<path d="{c}" fill="none" stroke="#ff6a1a" stroke-width="12" stroke-linecap="round" stroke-linejoin="round" opacity="0.45"/>' for c in CRACKS)}
  {''.join(f'<path d="{c}" fill="none" stroke="#ffc04a" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>' for c in CRACKS)}
</g>
<circle cx="{CX}" cy="{CY}" r="{R}" fill="none" stroke="#1c0d08" stroke-width="5"/>
'''

# Pico: mango en diagonal (abajo-izquierda -> arriba-derecha) y la cabeza curva perpendicular
HX, HY, HALF = 172, 246, 96
TOP = (HX + HALF * .7071, HY - HALF * .7071)
def _quad(p0, p1, p2, n=12):
    return [((1-t)**2*p0[0] + 2*(1-t)*t*p1[0] + t*t*p2[0], (1-t)**2*p0[1] + 2*(1-t)*t*p1[1] + t*t*p2[1]) for t in [i / n for i in range(n + 1)]]

def _poly(pts):
    return "M" + " L".join("%.1f %.1f" % p for p in pts) + " Z"

_outer = _quad((-100, 20), (-52, -26), (0, -30)) + _quad((0, -30), (52, -26), (100, 20))[1:]
_inner = _quad((100, 20), (50, 2), (0, -2))[1:] + _quad((0, -2), (-50, 2), (-100, 20))[1:-1]
HEAD = _poly(_outer + _inner)
EDGE = "M" + " L".join("%.1f %.1f" % (x, y + 6) for x, y in _quad((-86, 10), (-46, -24), (0, -26)) + _quad((0, -26), (46, -24), (86, 10))[1:])

def pick(mono=False):
    if mono:
        return f'''<g transform="translate({HX},{HY}) rotate(45)"><rect x="-12" y="-{HALF}" width="24" height="{HALF * 2}" rx="10" fill="#fff"/></g>
<g transform="translate({TOP[0]:.1f},{TOP[1]:.1f}) rotate(45)"><path d="{HEAD}" fill="#fff" stroke="#fff" stroke-width="6" stroke-linejoin="round"/></g>'''
    return f'''<defs>
  <linearGradient id="wood" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#6b3f1f"/><stop offset="0.5" stop-color="#b07a42"/><stop offset="1" stop-color="#5a321a"/></linearGradient>
  <linearGradient id="iron" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7d7f86"/><stop offset="1" stop-color="#34353a"/></linearGradient>
</defs>
<g transform="translate({HX},{HY}) rotate(45)">
  <rect x="-12" y="-{HALF}" width="24" height="{HALF * 2 + 4}" rx="12" fill="#1c0d08"/>
  <rect x="-8.5" y="-{HALF - 2}" width="17" height="{HALF * 2}" rx="8" fill="url(#wood)"/>
  <rect x="-8.5" y="{HALF - 44}" width="17" height="8" fill="#f2b134"/><rect x="-8.5" y="{HALF - 30}" width="17" height="8" fill="#f2b134"/>
</g>
<g transform="translate({TOP[0]:.1f},{TOP[1]:.1f}) rotate(45)">
  <path d="{HEAD}" fill="#8a8d96" stroke="#1c0d08" stroke-width="9" stroke-linejoin="round"/>
  <path d="{EDGE}" fill="none" stroke="#f2b134" stroke-width="5" stroke-linecap="round"/>
  <rect x="-17" y="-32" width="34" height="30" rx="6" fill="#4a4b52" stroke="#1c0d08" stroke-width="6"/>
</g>'''

def sparks():
    tip = (TOP[0] + .7071 * (-100 - 20), TOP[1] + .7071 * (-100 + 20))  # punta izquierda de la cabeza, sobre la costra
    out = []
    for dx, dy, s in [(0, 0, 13), (-20, 14, 7), (12, 20, 6), (-6, -18, 5)]:
        x, y = tip[0] + dx, tip[1] + dy
        out.append(f'<path d="M{x} {y - s} L{x + s * .28} {y - s * .28} L{x + s} {y} L{x + s * .28} {y + s * .28} L{x} {y + s} '
                   f'L{x - s * .28} {y + s * .28} L{x - s} {y} L{x - s * .28} {y - s * .28} Z" fill="#fff2b8"/>')
    return ''.join(out)

def svg(body, view="0 0 432 432", size=432):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="{view}">{body}</svg>\n'

fg = sun() + pick() + sparks()
files = {
    "background.svg": svg(background()),
    "foreground.svg": svg(fg),
    "monochrome.svg": svg(sun(True) + pick(True)),
    # icono completo (Play 512, lanzador antiguo e icono del proyecto): la zona visible del adaptable, a sangre
    "full.svg": svg(background() + fg, "72 72 288 288", 512),
}
for name, text in files.items():
    open(name, "w", encoding="utf-8").write(text)
print("ok", list(files))

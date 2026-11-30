# Génère les SVG de l'icône WeekUp, puis les PNG 1024 px utilisés par flutter_launcher_icons :
#   python3 generate.py . && for f in icon background foreground monochrome; do inkscape $f.svg -o $f.png -w 1024 -h 1024; done
#   cd ../../.. && dart run flutter_launcher_icons
# Bannières Play Store : la police Roboto doit être visible par fontconfig (ex. ajouter
# assets/google_fonts dans un fonts.conf passé via FONTCONFIG_FILE), puis :
#   inkscape banner_fr.svg -o banner_fr.png -b '#120B16' -w 1024 -h 500
import math, sys
out = sys.argv[1]
PEACH = '#fea071'; CREAM = '#fff1e6'; NIGHT = '#120B16'; DUSK = '#5B3767'
SURF = '#2B1D34'; FAINT = '#6E6075'
C = (500, 530)

def pt(deg, r):  # deg: clock angle, 0 = 12h, clockwise
    a = math.radians(deg - 90)
    return C[0] + r*math.cos(a), C[1] + r*math.sin(a)

def bell(deg, mono):
    # demi-disque tourné vers le centre du réveil
    cx, cy = pt(deg, 335); r = 112
    a = math.radians(deg - 90)
    # extrémités de la base, perpendiculaires au rayon
    px, py = -math.sin(a), math.cos(a)
    x1, y1 = cx + px*r, cy + py*r
    x2, y2 = cx - px*r, cy - py*r
    return f'<path d="M{x1:.1f},{y1:.1f} A{r},{r} 0 0 0 {x2:.1f},{y2:.1f} Z" fill="{"#fff" if mono else PEACH}"/>'

def motif(mono=False):
    ink = '#fff' if mono else PEACH
    hand = '#fff' if mono else CREAM
    s = []
    for d in (-42, 42):
        s.append(bell(d, mono))
    # pieds
    for d in (140, 220):
        x1, y1 = pt(d, 290); x2, y2 = pt(d, 395)
        s.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{ink}" stroke-width="54" stroke-linecap="round"/>')
    # bouton
    s.append(f'<rect x="{C[0]-34}" y="{C[1]-352}" width="68" height="44" rx="14" fill="{ink}"/>')
    # cadran
    s.append(f'<circle cx="{C[0]}" cy="{C[1]}" r="290" fill="{"none" if mono else SURF}" stroke="{ink}" stroke-width="58"/>')
    # aiguilles 10h10
    for d, l in ((305, 150), (60, 205)):
        x, y = pt(d, l)
        s.append(f'<line x1="{C[0]}" y1="{C[1]}" x2="{x:.1f}" y2="{y:.1f}" stroke="{hand}" stroke-width="40" stroke-linecap="round"/>')
    s.append(f'<circle cx="{C[0]}" cy="{C[1]}" r="34" fill="{ink}"/>')
    # la semaine : 5 jours actifs + week-end
    sp = 58; y = C[1] + 150
    for i in range(7):
        x = C[0] + (i - 3)*sp
        if i < 5:
            s.append(f'<circle cx="{x}" cy="{y}" r="20" fill="{ink}"/>')
        else:
            s.append(f'<circle cx="{x}" cy="{y}" r="15" fill="none" stroke="{"#fff" if mono else FAINT}" stroke-width="8"/>')
    return '\n  '.join(s)

def bg():
    return f'''<defs>
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
   <stop offset="0" stop-color="{DUSK}"/><stop offset="1" stop-color="{NIGHT}"/>
  </linearGradient>
  <radialGradient id="sun" cx="0.5" cy="1.02" r="0.62">
   <stop offset="0" stop-color="{PEACH}" stop-opacity="0.75"/>
   <stop offset="0.55" stop-color="{PEACH}" stop-opacity="0.18"/>
   <stop offset="1" stop-color="{PEACH}" stop-opacity="0"/>
  </radialGradient>
 </defs>
 <rect width="1000" height="1000" fill="url(#sky)"/>
 <rect width="1000" height="1000" fill="url(#sun)"/>'''

def svg(body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1000 1000">\n {body}\n</svg>\n'

def scaled(m, k):
    return f'<g transform="translate(500 500) scale({k}) translate(-500 -500)">\n  {m}\n </g>'

BANNER = {
  'fr': ('Le réveil qui suit ta semaine', 'Une semaine sur deux · Jours fériés · Mode vacances'),
  'en': ('The alarm that follows your week', 'Every other week · Holidays · Vacation mode'),
}

def banner(lang):
    """Bannière Play Store (1024 × 500) : réveil à gauche, texte à droite."""
    tagline, features = BANNER[lang]
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="500" viewBox="0 0 1024 500">
 <defs>
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
   <stop offset="0" stop-color="{DUSK}"/><stop offset="1" stop-color="{NIGHT}"/>
  </linearGradient>
  <radialGradient id="sun" gradientUnits="userSpaceOnUse" cx="260" cy="560" r="420">
   <stop offset="0" stop-color="{PEACH}" stop-opacity="0.7"/>
   <stop offset="0.55" stop-color="{PEACH}" stop-opacity="0.15"/>
   <stop offset="1" stop-color="{PEACH}" stop-opacity="0"/>
  </radialGradient>
 </defs>
 <rect width="1024" height="500" fill="url(#sky)"/>
 <rect width="1024" height="500" fill="url(#sun)"/>
 <g transform="translate(260 250) scale(0.5) translate(-500 -472)">
  {motif()}
 </g>
 <g font-family="Roboto">
  <text x="480" y="228" font-size="104" font-weight="700" fill="{CREAM}">WeekUp</text>
  <text x="484" y="288" font-size="34" font-weight="500" fill="{PEACH}">{tagline}</text>
  <text x="485" y="336" font-size="21" fill="#A898AE">{features}</text>
 </g>
</svg>
'''

files = {
  'banner_fr.svg': banner('fr'),                                    # Play Store, 1024 × 500
  'banner_en.svg': banner('en'),
  'icon.svg': svg(bg() + '\n ' + scaled(motif(), 0.78)),           # iOS / Play Store
  'background.svg': svg(bg()),                                      # Android adaptive
  'foreground.svg': svg(scaled(motif(), 0.56)),                     # zone sûre 66 %
  'monochrome.svg': svg(scaled(motif(True), 0.56)),                 # Android 13 + notifications
}
for n, c in files.items():
    open(f'{out}/{n}', 'w').write(c)

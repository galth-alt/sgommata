"""Disegna l'icona del gioco (SVG) in art/icona/. Poi tools/render_icon.gd la converte nei PNG per Android.
Uso: python3 tools/make_icon.py && godot --headless --path . -s tools/render_icon.gd
Android ritaglia i bordi: la parte importante deve stare nel cerchio centrale di raggio 132 (su 432)."""
import math, pathlib
OUT = pathlib.Path(__file__).resolve().parent.parent / 'art' / 'icona'
INK = '#1b1230'
def doc(body): return f'<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432" viewBox="0 0 432 432">{body}</svg>\n'
def rays():
    s = ''
    for i in range(12):
        a = math.tau * i / 12; b = a + math.tau / 24
        p = [(216 + 420 * math.cos(t), 236 + 420 * math.sin(t)) for t in (a, b)]
        s += f'<path d="M216 236L{p[0][0]:.1f} {p[0][1]:.1f}L{p[1][0]:.1f} {p[1][1]:.1f}Z" fill="#ffd23f" fill-opacity="0.55"/>'
    return s
BACK = ('<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffb52e"/><stop offset="1" stop-color="#f2402f"/></linearGradient></defs>'
        '<rect width="432" height="432" fill="url(#g)"/>' + rays())
def wheel(x, y, w, h):
    return (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="17" fill="{INK}"/>'
            f'<rect x="{x+9}" y="{y+12}" width="{w-18}" height="{h-24}" rx="9" fill="#4a3f63"/>'
            + ''.join(f'<rect x="{x+9}" y="{y+18+k*17}" width="{w-18}" height="6" fill="{INK}"/>' for k in range(int((h - 30) / 17))))
def puff(x, y, r): return f'<circle cx="{x}" cy="{y}" r="{r+7}" fill="{INK}"/>', f'<circle cx="{x}" cy="{y}" r="{r}" fill="#ffffff"/><circle cx="{x+r*.2:.1f}" cy="{y+r*.25:.1f}" r="{r*.72:.1f}" fill="#dfe9ff"/>'
def kart():
    st = f'stroke="{INK}" stroke-width="9" stroke-linejoin="round"'
    smoke = [puff(*p) for p in ((118, 300, 24), (146, 318, 18), (314, 300, 24), (286, 318, 18))]
    return (''.join(a for a, _ in smoke) + ''.join(b for _, b in smoke) +
        '<g transform="rotate(-9 216 226)">'
        + wheel(104, 206, 50, 92) + wheel(278, 206, 50, 92) +
        f'<path d="M150 206H282L296 268Q298 290 276 290H156Q134 290 136 268Z" fill="#19b5c9" {st}/>'      # scocca
        f'<path d="M184 208H248L256 288H176Z" fill="#ffffff"/>'                                            # banda
        f'<path d="M150 206H282L296 268Q298 290 276 290H156Q134 290 136 268Z" fill="none" {st}/>'
        f'<rect x="122" y="272" width="188" height="28" rx="14" fill="#ffd23f" {st}/>'                     # paraurti
        f'<circle cx="162" cy="244" r="13" fill="#fff6c9" {st}/><circle cx="270" cy="244" r="13" fill="#fff6c9" {st}/>'
        f'<path d="M146 176Q142 98 216 98Q290 98 286 176Q286 216 216 216Q146 216 146 176Z" fill="#e8324a" {st}/>' # casco
        f'<path d="M202 99Q216 97 230 99V138H202Z" fill="#ffffff"/>'
        f'<path d="M158 150Q216 130 274 150Q280 192 254 198Q216 206 178 198Q152 192 158 150Z" fill="#2b2147" {st}/>' # visiera
        '<ellipse cx="194" cy="172" rx="13" ry="17" fill="#ffffff"/><ellipse cx="238" cy="172" rx="13" ry="17" fill="#ffffff"/>'
        f'<circle cx="198" cy="175" r="7.5" fill="{INK}"/><circle cx="242" cy="175" r="7.5" fill="{INK}"/>'
        f'<path d="M178 154L208 162M254 154L224 162" stroke="#ffd23f" stroke-width="7" stroke-linecap="round"/>'
        '</g>')
MONO = ('<g transform="rotate(-9 216 226)" fill="#ffffff"><rect x="104" y="206" width="42" height="92" rx="16"/><rect x="286" y="206" width="42" height="92" rx="16"/>'
        '<path fill-rule="evenodd" d="M146 176Q142 98 216 98Q290 98 286 176Q286 206 250 212H182Q146 206 146 176ZM160 152Q216 134 272 152Q278 190 252 196Q216 203 180 196Q154 190 160 152Z"/>'
        '<path d="M156 222H276L282 268Q284 296 262 296H170Q148 296 150 268Z"/></g>')
OUT.mkdir(parents=True, exist_ok=True)
(OUT / 'sfondo.svg').write_text(doc(BACK)); (OUT / 'davanti.svg').write_text(doc(kart())); (OUT / 'mono.svg').write_text(doc(MONO))
# icona intera: ingrandita, perche qui nessuno ritaglia i bordi
(OUT.parent.parent / 'icon.svg').write_text(doc(f'<clipPath id="c"><rect width="432" height="432" rx="84"/></clipPath><g clip-path="url(#c)">{BACK}<g transform="translate(216 216) scale(1.36) translate(-216 -208)">{kart()}</g></g>'))

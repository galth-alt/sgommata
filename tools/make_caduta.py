"""Sintetizza i suoni di Nastro d'Arcobaleno in audio/: caduta.wav (il fischio di chi precipita) e lanterne.wav (il ritorno in pista). Uso: python3 tools/make_caduta.py"""
import math, pathlib, wave
from array import array
R = 22050; T = math.tau; OUT = pathlib.Path(__file__).resolve().parent.parent / 'audio'
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
WAVES = {'sega': lambda p: 2 * p - 1, 'quadra': lambda p: 1. if p < .5 else -1., 'impulso': lambda p: 1. if p < .25 else -.6, 'tri': lambda p: 4 * abs(p - .5) - 1, 'sin': lambda p: math.sin(T * p)}
_notes = {}
def note(m, d, w='sega', att=.005, dec=1.5, cut=.5, drive=0., detune=0., vib=0., octave=0.):
    """Una nota: onda, filtro dolce, attacco e decadimento. Uguali richieste riusano lo stesso suono."""
    key = (m, round(d, 3), w, att, dec, cut, drive, detune, vib, octave)
    if key in _notes: return _notes[key]
    f = hz(m); n = int(d * R); s = array('f', bytes(4 * n)); wv = WAVES[w]; y = 0.; ph = 0.; ph2 = .3; rel = max(1, int(.02 * R)); k = att * R
    for i in range(n):
        t = i / R; g = f * (1 + vib * math.sin(T * 5.6 * t) * min(1, t * 5)); ph += g / R; v = wv(ph % 1)
        if detune: ph2 += g * (1 + detune) / R; v = (v + wv(ph2 % 1)) * .5
        if octave: v += octave * math.sin(T * ph * 2)
        if drive: v = math.tanh(v * drive)
        y += (v - y) * cut
        s[i] = y * min(1, i / k) * math.exp(-dec * t) * min(1, (n - i) / rel)
    _notes[key] = s
    return s

def save(name, s, peak, drive=0.):
    top = max(abs(x) for x in s); s = [math.tanh(x / top * drive) / math.tanh(drive) if drive else x / top for x in s]
    with wave.open(str(OUT / (name + '.wav')), 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes(array('h', (int(x * peak * 32767) for x in s)).tobytes())
    rms = math.sqrt(sum(x * x for x in s) / len(s)); print('%-20s %5.1f s  volume medio %.2f' % (name, len(s) / R, rms * peak))

def effects():
    n = int(1.15 * R); ph = 0.; s = []
    for i in range(n): # fischio che scende: il kart precipita
        t = i / R; ph += (1500 * math.exp(-1.5 * t) + 90) * (1 + .02 * math.sin(T * 9 * t)) / R; s.append((math.sin(T * ph) + .3 * math.sin(T * 2 * ph)) * min(1, t * 30) * (1 - t / 1.15) ** .7)
    save('caduta', s, .7)
    o = array('f', bytes(4 * int(1.5 * R)))
    for k, m in enumerate((66, 70, 73, 77, 82)): # lanterne: accordo che si apre verso l'alto
        for i, x in enumerate(note(m + 12, .9, 'sin', .01, 3.5, .9, 0, .004, 0, .3)):
            if int(k * .11 * R) + i < len(o): o[int(k * .11 * R) + i] += x
    save('lanterne', o, .6)

if __name__ == '__main__': effects()

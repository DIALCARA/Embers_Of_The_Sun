"""Genera la música del juego: bucles sin cortes, sintetizados aquí mismo (sin archivos de terceros).

Uso:  python tools/gen_music.py [pista ...]
Salida: assets/music/<pista>.wav  (16 bits, mono, 32 kHz; Godot los comprime con QOA al importar)

Pistas (core/feedback.gd decide cuándo suena cada una):
  mina        la mina en calma: guitarra punteada, colchón cálido y algún golpe de pico lejano
  expedicion  los descensos por la Grieta: bajo que empuja, batería y arpegio tenso
  gea         la cámara de Gea: tambores graves, ostinato frigio y campanas
  historia    las cinemáticas: colchón lento y caja de música

Cada bucle se renderiza con su cola (reverberación, notas largas) sumada al principio,
así el salto del final al principio no se nota. Se pueden reemplazar por pistas
compuestas a mano con el mismo nombre de archivo sin tocar el código.
"""
import math
import os
import random
import struct
import sys
import wave

RATE = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "music")
TABLE = 2048
TAU = 2 * math.pi


def table(harmonics):
    """Una onda de un ciclo con los armónicos dados (oscilador por tabla: rápido en Python)."""
    t = [sum(a * math.sin(TAU * h * i / TABLE) for h, a in harmonics) for i in range(TABLE)]
    peak = max(abs(x) for x in t)
    return [x / peak for x in t]


SINE = table([(1, 1.0)])
SOFT = table([(1, 1.0), (2, 0.25), (3, 0.08)])
BRIGHT = table([(h, 1.0 / h) for h in range(1, 9)])
PAD = table([(h, 0.8 / h ** 1.3) for h in range(1, 7)])
BASS = table([(1, 1.0), (2, 0.5), (3, 0.2), (4, 0.1)])
FLUTE = table([(1, 1.0), (2, 0.12), (3, 0.05)])
REED = table([(1, 1.0), (2, 0.6), (3, 0.45), (4, 0.25), (5, 0.18), (6, 0.1)])

NOTES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6,
         "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def midi(name):
    """'A3' -> 57."""
    pitch = name[:-1]
    return 12 * (int(name[-1]) + 1) + NOTES[pitch]


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


_cache = {}


def osc(tab, freq, dur, attack, decay, release, vol, vibrato=0.0, detune=0.0):
    """Nota por tabla: ataque lineal, caída exponencial ('decay' por segundo) y salida suave."""
    key = (id(tab), round(freq, 3), round(dur, 4), attack, decay, release, vol, vibrato, detune)
    if key in _cache:
        return _cache[key]
    n = int((dur + release) * RATE)
    hold = int(dur * RATE)
    out = [0.0] * n
    phase = 0.0
    inc = freq * (1 + detune) * TABLE / RATE
    k = math.exp(-decay / RATE)
    env = 1.0
    a = max(1, int(attack * RATE))
    r = max(1, int(release * RATE))
    for i in range(n):
        if vibrato:
            p = phase + vibrato * math.sin(TAU * 5.0 * i / RATE) * TABLE * 0.0015 * min(1.0, i / (RATE * 0.4))
        else:
            p = phase
        s = tab[int(p) % TABLE]
        g = env * (i / a if i < a else 1.0)
        if i >= hold:
            g *= 1.0 - (i - hold) / r
        out[i] = s * g * vol
        phase += inc
        env *= k
    _cache[key] = out
    return out


def pluck(freq, dur, vol):
    """Cuerda punteada: brillo que se apaga rápido sobre un cuerpo más largo."""
    a = osc(BRIGHT, freq, dur, 0.002, 9.0, 0.15, vol * 0.45)
    b = osc(SOFT, freq, dur, 0.002, 2.2, 0.25, vol * 0.7)
    return add_lists(a, b)


def add_lists(a, b):
    if len(a) < len(b):
        a, b = b, a
    out = list(a)
    for i, s in enumerate(b):
        out[i] += s
    return out


def noise_hit(dur, decay, vol, color, seed):
    """Ruido filtrado (color 0..1: 0 apagado, 1 brillante) para platillos, shakers y golpes."""
    key = ("noise", dur, decay, vol, color, seed)
    if key in _cache:
        return _cache[key]
    rnd = random.Random(seed)
    n = int(dur * RATE)
    out, y, prev = [], 0.0, 0.0
    for i in range(n):
        x = rnd.random() * 2 - 1
        y += color * (x - y)
        hp = y - prev if color > 0.6 else y
        prev = y
        out.append(hp * math.exp(-decay * i / RATE) * vol)
    _cache[key] = out
    return out


def drum(f0, f1, dur, decay, vol):
    """Bombo / tambor: seno que cae de f0 a f1."""
    key = ("drum", f0, f1, dur, decay, vol)
    if key in _cache:
        return _cache[key]
    n = int(dur * RATE)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        f = f1 + (f0 - f1) * math.exp(-t * 30)
        phase += TAU * f / RATE
        out.append(math.sin(phase) * math.exp(-t * decay) * min(1.0, i / 40) * vol)
    _cache[key] = out
    return out


def bell(freq, dur, vol):
    """Campana / caja de música: parciales inarmónicos."""
    out = osc(SINE, freq, dur, 0.002, 2.5, 0.3, vol)
    out = add_lists(out, osc(SINE, freq * 2.76, dur, 0.002, 5.0, 0.2, vol * 0.35))
    return add_lists(out, osc(SINE, freq * 5.4, dur * 0.5, 0.002, 9.0, 0.1, vol * 0.12))


class Track:
    def __init__(self, bpm, bars, beats_per_bar=4):
        self.beat = 60.0 / bpm
        self.length = int(bars * beats_per_bar * self.beat * RATE)
        self.bpb = beats_per_bar
        self.dry = [0.0] * (self.length + RATE * 6)   # cola: se vuelve a sumar al principio
        self.send = [0.0] * len(self.dry)               # lo que va a la reverberación

    def at(self, bar, beat=0.0):
        return int(((bar * self.bpb) + beat) * self.beat * RATE)

    def put(self, samples, start, wet=0.3, dry=1.0):
        d, s = self.dry, self.send
        for i, x in enumerate(samples):
            j = start + i
            if j >= len(d):
                break
            d[j] += x * dry
            s[j] += x * wet

    def render(self, name, reverb=0.35, room=0.84):
        L = self.length
        # el sobrante del final suena al principio (las notas que cruzan el bucle)
        dry = self.dry[:L]
        send = self.send[:L]
        for i in range(L, len(self.dry)):
            dry[i - L] += self.dry[i]
            send[i - L] += self.send[i]
        wet = schroeder(send + send, room)[L:]   # dos vueltas: la reverb ya llega "caliente" al bucle
        out = [dry[i] + wet[i] * reverb for i in range(L)]
        save(name, out)


def schroeder(x, room):
    """Reverberación de Schroeder: 4 peines en paralelo + 2 pasatodo."""
    n = len(x)
    acc = [0.0] * n
    for ms, damp in ((29.7, 0.25), (37.1, 0.3), (41.1, 0.28), (43.7, 0.22)):
        d = int(ms * RATE / 1000)
        buf = [0.0] * d
        idx = 0
        lp = 0.0
        for i in range(n):
            y = buf[idx]
            lp += damp * (y - lp)
            buf[idx] = x[i] + lp * room
            acc[i] += y
            idx += 1
            if idx == d:
                idx = 0
    for ms in (5.0, 1.7):
        d = int(ms * RATE / 1000)
        buf = [0.0] * d
        idx = 0
        g = 0.6
        for i in range(n):
            b = buf[idx]
            y = -acc[i] * g + b
            buf[idx] = acc[i] + b * g
            acc[i] = y
            idx += 1
            if idx == d:
                idx = 0
    return [v * 0.25 for v in acc]


def _lowpass(x, cutoff):
    """Paso bajo de un polo (para separar graves y agudos)."""
    a = 1.0 - math.exp(-2.0 * math.pi * cutoff / RATE)
    y, out = 0.0, [0.0] * len(x)
    for i, v in enumerate(x):
        y += a * (v - y)
        out[i] = y
    return out


def phone_master(x):
    """Mezcla pensada para el altavoz de un móvil (que casi no reproduce graves):
    quita los graves profundos (<~120 Hz, solo restan volumen), refuerza medios y agudos
    (>~700 Hz) y satura un poco: los bajos se siguen "oyendo" por sus armónicos y sube el volumen
    percibido. En auriculares sigue sonando bien."""
    lo = _lowpass(_lowpass(x, 120.0), 120.0)
    body = [x[i] - lo[i] for i in range(len(x))]
    mid_lo = _lowpass(body, 700.0)
    out = [body[i] + 0.6 * (body[i] - mid_lo[i]) for i in range(len(body))]
    peak = max(abs(v) for v in out) or 1.0
    drive = 2.2
    norm = math.tanh(drive)
    return [math.tanh(v / peak * drive) / norm for v in out]


def save(name, samples):
    samples = phone_master(samples)
    peak = max(abs(s) for s in samples) or 1.0
    gain = 0.9 / peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(s * gain * 32767)) for s in samples))
    print("ok", name, f"{len(samples) / RATE:.1f}s")


def chord(names):
    return [midi(n) for n in names.split()]


# =============================================================================
# La mina: re dórico, tranquilo (84 bpm, 16 compases)

def mina():
    t = Track(84, 16)
    prog = ["D3 A3 E4 F4", "D3 A3 E4 F4", "Bb2 F3 D4 A4", "C3 G3 E4 G4",
            "D3 A3 E4 F4", "D3 A3 C4 F4", "G2 D3 Bb3 F4", "A2 E3 C#4 E4"]
    arp = [0, 1, 2, 1, 3, 1, 2, 1]
    for bar in range(16):
        c = chord(prog[bar % 8])
        root = c[0]
        # bajo suave en blancas
        for half in (0, 2):
            t.put(osc(BASS, hz(root - 12), t.beat * 1.9, 0.01, 1.2, 0.3, 0.32), t.at(bar, half), wet=0.1)
        # colchón
        for m in c[1:]:
            t.put(osc(PAD, hz(m), t.beat * 4, 0.6, 0.2, 0.8, 0.07, detune=0.003), t.at(bar), wet=0.6)
            t.put(osc(PAD, hz(m), t.beat * 4, 0.6, 0.2, 0.8, 0.05, detune=-0.004), t.at(bar), wet=0.6)
        # guitarra punteada en corcheas (en la segunda mitad, una octava más arriba a veces)
        for i, k in enumerate(arp):
            m = c[k] + (12 if bar >= 8 and i in (4, 6) else 0)
            vol = 0.22 if i % 2 == 0 else 0.15
            t.put(pluck(hz(m), t.beat * 0.9, vol), t.at(bar, i * 0.5), wet=0.35)
        # golpe de pico lejano: una campanita metálica en el 1 de cada dos compases
        if bar % 2 == 1:
            t.put(bell(hz(midi("A5")), 0.4, 0.06), t.at(bar, 0), wet=0.8, dry=0.4)
        # pulso suave desde el compás 4
        if bar >= 4:
            t.put(drum(90, 50, 0.4, 9, 0.28), t.at(bar, 0), wet=0.05)
            t.put(drum(90, 50, 0.4, 9, 0.18), t.at(bar, 2.5), wet=0.05)
            for e in range(8):
                t.put(noise_hit(0.05, 60, 0.04 if e % 2 else 0.025, 0.9, 11 + e), t.at(bar, e * 0.5 + 0.02), wet=0.2)
    # melodía (flauta) en los compases 8..15: pentatónica de re menor
    mel = [("A4", 8, 0, 1.5), ("C5", 8, 1.5, 0.5), ("D5", 8, 2, 2),
           ("F5", 9, 0, 1), ("E5", 9, 1, 1), ("D5", 9, 2, 2),
           ("D5", 10, 0, 1.5), ("C5", 10, 1.5, 0.5), ("A4", 10, 2, 2),
           ("G4", 11, 0, 1), ("A4", 11, 1, 1), ("C5", 11, 2, 2),
           ("A4", 12, 0, 1.5), ("C5", 12, 1.5, 0.5), ("D5", 12, 2, 1.5), ("F5", 12, 3.5, 0.5),
           ("G5", 13, 0, 1), ("F5", 13, 1, 1), ("D5", 13, 2, 2),
           ("F5", 14, 0, 1.5), ("D5", 14, 1.5, 0.5), ("C5", 14, 2, 2),
           ("E5", 15, 0, 2), ("C#5", 15, 2, 2)]
    for name, bar, beat, beats in mel:
        t.put(osc(FLUTE, hz(midi(name)), t.beat * beats * 0.95, 0.06, 0.4, 0.25, 0.16, vibrato=1.0),
              t.at(bar, beat), wet=0.5)
    t.render("mina", reverb=0.45)


# =============================================================================
# Expedición: la menor, con empuje (112 bpm, 16 compases)

def expedicion():
    t = Track(112, 16)
    prog = ["A2 E3 A3 C4", "A2 E3 A3 C4", "F2 C3 A3 C4", "G2 D3 B3 D4",
            "A2 E3 A3 C4", "A2 E3 A3 E4", "F2 C3 A3 F4", "E2 B2 G#3 E4"]
    for bar in range(16):
        c = chord(prog[bar % 8])
        root = c[0]
        # bajo en corcheas, con salto de octava al final del compás
        for e in range(8):
            m = root + (12 if e in (3, 7) else 0)
            t.put(pluck(hz(m), t.beat * 0.45, 0.42 if e % 2 == 0 else 0.3), t.at(bar, e * 0.5), wet=0.05)
        # colchón
        for m in c[1:]:
            t.put(osc(REED, hz(m), t.beat * 4, 0.3, 0.3, 0.4, 0.035, detune=0.002), t.at(bar), wet=0.5)
        # arpegio tenso en semicorcheas en la segunda mitad
        if bar >= 8:
            arp = [c[1] + 12, c[2] + 12, c[3] + 12, c[2] + 12]
            for s in range(16):
                t.put(osc(BRIGHT, hz(arp[s % 4]), t.beat * 0.2, 0.002, 14, 0.05, 0.07), t.at(bar, s * 0.25), wet=0.4)
        # batería
        t.put(drum(130, 45, 0.45, 8, 0.55), t.at(bar, 0), wet=0.05)
        t.put(drum(130, 45, 0.45, 8, 0.5), t.at(bar, 2), wet=0.05)
        if bar % 2 == 1:
            t.put(drum(130, 45, 0.45, 8, 0.4), t.at(bar, 3.5), wet=0.05)
        for e in range(8):
            if e % 2 == 1:
                t.put(noise_hit(0.06, 50, 0.08, 0.95, 20 + e), t.at(bar, e * 0.5), wet=0.15)
        if bar >= 4:
            for b in (1, 3):  # caja: ruido + tono
                t.put(noise_hit(0.18, 22, 0.16, 0.7, 40 + b), t.at(bar, b), wet=0.35)
                t.put(drum(220, 160, 0.12, 25, 0.15), t.at(bar, b), wet=0.2)
    # melodía en los compases 8..15
    mel = [("E5", 8, 0, 1), ("C5", 8, 1, 0.5), ("D5", 8, 1.5, 0.5), ("E5", 8, 2, 2),
           ("A5", 9, 0, 1), ("G5", 9, 1, 1), ("E5", 9, 2, 2),
           ("F5", 10, 0, 1), ("E5", 10, 1, 0.5), ("D5", 10, 1.5, 0.5), ("C5", 10, 2, 2),
           ("D5", 11, 0, 1), ("B4", 11, 1, 1), ("G4", 11, 2, 2),
           ("E5", 12, 0, 1), ("C5", 12, 1, 0.5), ("D5", 12, 1.5, 0.5), ("E5", 12, 2, 1), ("A5", 12, 3, 1),
           ("B5", 13, 0, 1), ("A5", 13, 1, 1), ("E5", 13, 2, 2),
           ("F5", 14, 0, 1), ("A5", 14, 1, 1), ("C6", 14, 2, 1), ("A5", 14, 3, 1),
           ("G#5", 15, 0, 2), ("E5", 15, 2, 2)]
    for name, bar, beat, beats in mel:
        t.put(osc(REED, hz(midi(name)), t.beat * beats * 0.9, 0.02, 0.8, 0.15, 0.1, vibrato=0.6),
              t.at(bar, beat), wet=0.35)
    t.render("expedicion", reverb=0.3, room=0.78)


# =============================================================================
# Gea: do frigio, tambores graves (120 bpm, 16 compases)

def gea():
    t = Track(120, 16)
    prog = ["C2 G2 C3 Eb3", "Db2 Ab2 Db3 F3", "C2 G2 C3 Eb3", "Bb1 F2 Bb2 Db3",
            "C2 G2 C3 Eb3", "Db2 Ab2 Db3 F3", "Ab1 Eb2 Ab2 C3", "G1 D2 G2 B2"]
    taiko = [1, 0, 0, 1, 0, 0, 1, 0]
    for bar in range(16):
        c = chord(prog[bar % 8])
        root = c[0]
        # dron grave
        t.put(osc(BASS, hz(root), t.beat * 4, 0.05, 0.3, 0.3, 0.3), t.at(bar), wet=0.2)
        # ostinato en corcheas
        osti = [0, 12, 3, 12, 0, 12, 1, 12] if bar % 8 in (0, 2, 4) else [0, 12, 3, 12, 5, 3, 1, 12]
        for e, iv in enumerate(osti):
            t.put(pluck(hz(root + 12 + iv), t.beat * 0.45, 0.26), t.at(bar, e * 0.5), wet=0.15)
        # coro oscuro arriba
        for m in c[1:]:
            t.put(osc(PAD, hz(m + 12), t.beat * 4, 0.4, 0.1, 0.5, 0.05, vibrato=0.4), t.at(bar), wet=0.7)
        # tambores
        for e, hit in enumerate(taiko):
            if hit:
                t.put(drum(95, 42, 0.7, 5, 0.7), t.at(bar, e * 0.5), wet=0.3)
        if bar >= 4:
            for e in (2, 5, 7):
                t.put(drum(180, 110, 0.25, 14, 0.28), t.at(bar, e * 0.5), wet=0.25)
        if bar >= 8:
            for e in range(8):
                t.put(noise_hit(0.07, 40, 0.05, 0.95, 60 + e), t.at(bar, e * 0.5 + 0.25), wet=0.2)
        # campana al empezar cada frase
        if bar % 4 == 0:
            t.put(bell(hz(root + 36), 1.6, 0.14), t.at(bar), wet=0.8)
    t.render("gea", reverb=0.4, room=0.86)


# =============================================================================
# Historia (cinemáticas): mi menor, lento (68 bpm, 12 compases)

def historia():
    t = Track(68, 12)
    prog = ["E2 B2 E3 G3 B3", "C2 G2 C3 E3 G3", "G2 D3 G3 B3 D4", "D2 A2 D3 F#3 A3",
            "E2 B2 E3 G3 B3", "C2 G2 C3 E3 G3", "A1 E2 A2 C3 E3", "B1 F#2 B2 D#3 F#3"]
    for bar in range(12):
        c = chord(prog[bar % 8])
        t.put(osc(BASS, hz(c[0]), t.beat * 4, 0.3, 0.3, 0.8, 0.25), t.at(bar), wet=0.4)
        for m in c[1:]:
            t.put(osc(PAD, hz(m), t.beat * 4, 1.0, 0.1, 1.2, 0.06, detune=0.003), t.at(bar), wet=0.8)
            t.put(osc(PAD, hz(m), t.beat * 4, 1.0, 0.1, 1.2, 0.05, detune=-0.003), t.at(bar), wet=0.8)
    mel = [("B4", 0, 0, 2), ("E5", 0, 2, 1), ("G5", 0, 3, 1),
           ("E5", 1, 0, 2), ("C5", 1, 2, 2),
           ("D5", 2, 0, 1), ("G5", 2, 1, 1), ("B5", 2, 2, 2),
           ("A5", 3, 0, 2), ("F#5", 3, 2, 2),
           ("G5", 4, 0, 1), ("F#5", 4, 1, 1), ("E5", 4, 2, 2),
           ("G5", 5, 0, 1), ("E5", 5, 1, 1), ("C5", 5, 2, 2),
           ("E5", 6, 0, 1), ("C5", 6, 1, 1), ("A4", 6, 2, 2),
           ("B4", 7, 0, 2), ("D#5", 7, 2, 2),
           ("E5", 8, 0, 3), ("B4", 8, 3, 1),
           ("C5", 9, 0, 2), ("E5", 9, 2, 2),
           ("D5", 10, 0, 2), ("B4", 10, 2, 2),
           ("A4", 11, 0, 2), ("F#4", 11, 2, 2)]
    for name, bar, beat, beats in mel:
        t.put(bell(hz(midi(name)), t.beat * beats, 0.13), t.at(bar, beat), wet=0.6)
    t.render("historia", reverb=0.55, room=0.88)


TRACKS = {"mina": mina, "expedicion": expedicion, "gea": gea, "historia": historia}

if __name__ == "__main__":
    for name in sys.argv[1:] or TRACKS:
        _cache.clear()
        TRACKS[name]()

"""Genera los efectos de sonido del juego (sintéticos, sin depender de archivos de terceros).

Uso:  python tools/gen_sounds.py
Salida: assets/sfx/*.wav  (16 bits, mono, 44.1 kHz)

Cada efecto se puede reemplazar por otro con el mismo nombre de archivo sin tocar el código
(core/feedback.gd decide cuándo suena cada uno). La música está en tools/gen_music.py.
"""
import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")

BELL = ((1, 1.0), (2.76, 0.45), (5.4, 0.22), (8.93, 0.08))      # parciales de campana / cristal
METAL = ((1, 1.0), (1.47, 0.6), (2.09, 0.45), (2.56, 0.3), (3.9, 0.15))
WARM = ((1, 1.0), (2, 0.35), (3, 0.12), (4, 0.05))


def tone(freq, dur, decay, volume=0.6, harmonics=((1, 1.0), (2, 0.3), (3, 0.1)), attack=0.002):
    """Nota con decaimiento exponencial y algunos armónicos (suena menos 'pitido')."""
    n = int(RATE * dur)
    out = []
    for i in range(n):
        t = i / RATE
        env = math.exp(-t * decay) * min(1.0, i / (RATE * attack))  # ataque corto (sin clic)
        s = sum(a * math.sin(2 * math.pi * freq * h * t) for h, a in harmonics)
        out.append(s * env * volume)
    return out


def sweep(f0, f1, dur, decay, volume=0.6, harmonics=((1, 1.0), (2, 0.2))):
    """Tono que se desliza de f0 a f1 (golpes graves, caídas)."""
    n = int(RATE * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / RATE
        f = f0 + (f1 - f0) * (i / n)
        phase += 2 * math.pi * f / RATE
        env = math.exp(-t * decay) * min(1.0, i / (RATE * 0.003))
        out.append(sum(a * math.sin(phase * h) for h, a in harmonics) * env * volume)
    return out


def noise(dur, decay, volume=0.3, seed=1):
    rnd = random.Random(seed)
    n = int(RATE * dur)
    return [(rnd.random() * 2 - 1) * math.exp(-(i / RATE) * decay) * volume for i in range(n)]


def swell(samples, rise):
    """Entrada suave: el sonido crece durante 'rise' segundos."""
    k = RATE * rise
    return [s * min(1.0, i / k) for i, s in enumerate(samples)]


def lowpass(samples, a):
    """Filtro de un polo: a pequeño = más apagado (0..1)."""
    out, y = [], 0.0
    for s in samples:
        y += a * (s - y)
        out.append(y)
    return out


def highpass(samples, a):
    lp = lowpass(samples, a)
    return [s - l for s, l in zip(samples, lp)]


def mix(*tracks, offsets=None):
    offsets = offsets or [0.0] * len(tracks)
    length = max(int(o * RATE) + len(t) for t, o in zip(tracks, offsets))
    out = [0.0] * length
    for t, o in zip(tracks, offsets):
        start = int(o * RATE)
        for i, s in enumerate(t):
            out[start + i] += s
    return out


def save(name, samples):
    peak = max(abs(s) for s in samples) or 1.0
    gain = 0.85 / peak if peak > 0.85 else 1.0
    fade = int(RATE * 0.01)  # final sin clic
    for i in range(min(fade, len(samples))):
        samples[-1 - i] *= i / fade
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(s * gain * 32767)) for s in samples))
    print("ok", name, f"{len(samples) / RATE:.2f}s")


if __name__ == "__main__":
    # --- Mina e interfaz ---------------------------------------------------------
    # Toque: golpe corto y seco (pico contra roca)
    save("tap.wav", mix(tone(420, 0.09, 45, 0.5), noise(0.04, 120, 0.35)))

    # Compra: dos notas ascendentes
    save("buy.wav", mix(tone(784, 0.12, 22, 0.45), tone(1175, 0.18, 18, 0.45), offsets=[0.0, 0.07]))

    # Cobrar ganancias: arpegio de monedas
    save("collect.wav", mix(
        tone(1047, 0.25, 12, 0.4), tone(1319, 0.25, 12, 0.4),
        tone(1568, 0.25, 12, 0.4), tone(2093, 0.45, 8, 0.35),
        offsets=[0.0, 0.07, 0.14, 0.21],
    ))

    # Logro / hito: acorde de campanas brillante
    save("achievement.wav", mix(
        tone(1319, 1.0, 5, 0.3, BELL), tone(1661, 1.0, 5, 0.25, BELL),
        tone(1976, 1.1, 4.5, 0.25, BELL), tone(2637, 0.9, 6, 0.15, BELL),
        offsets=[0.0, 0.06, 0.12, 0.2],
    ))

    # Pasar página en las cinemáticas y el diario: papel + nota suave
    save("page.wav", mix(
        highpass(lowpass(noise(0.14, 25, 0.25, seed=7), 0.5), 0.05),
        tone(880, 0.35, 9, 0.12, WARM, attack=0.02),
        offsets=[0.0, 0.03],
    ))

    # Liberar a un Hundido: acorde cálido que sube (re mayor)
    save("rescue.wav", mix(
        tone(294, 1.2, 3.5, 0.25, WARM, attack=0.01),
        tone(587, 0.9, 5, 0.3, WARM), tone(740, 0.9, 5, 0.28, WARM),
        tone(880, 0.9, 5, 0.26, WARM), tone(1175, 1.0, 4.5, 0.24, BELL),
        offsets=[0.0, 0.0, 0.08, 0.16, 0.26],
    ))

    # Prestige / temblor de Gea: retumbo largo
    save("quake.wav", mix(
        swell(lowpass(noise(1.6, 2.2, 0.9, seed=3), 0.02), 0.25),
        sweep(55, 38, 1.6, 2.0, 0.6),
        lowpass(noise(0.5, 6, 0.4, seed=4), 0.08),
        offsets=[0.0, 0.0, 0.35],
    ))

    # Transición por la Grieta: soplido que sube y baja
    n = int(RATE * 0.9)
    rnd = random.Random(9)
    out, y = [], 0.0
    for i in range(n):
        p = i / n
        a = 0.02 + 0.25 * math.sin(math.pi * p)   # el filtro se abre a la mitad
        y += a * ((rnd.random() * 2 - 1) - y)
        out.append(y * math.sin(math.pi * p) ** 1.5 * 0.9)
    save("whoosh.wav", out)

    # --- Expediciones ----------------------------------------------------------
    # Romper un bloque: desmoronamiento grave
    save("dig.wav", mix(
        lowpass(noise(0.16, 28, 0.6, seed=2), 0.18),
        sweep(160, 80, 0.12, 30, 0.45),
        noise(0.03, 150, 0.2, seed=5),
    ))

    # Pepita de oro: tintineo corto
    save("gold.wav", mix(
        tone(1760, 0.2, 22, 0.28, BELL), tone(2637, 0.18, 26, 0.2, BELL),
        offsets=[0.0, 0.035],
    ))

    # Geoda: cristal que resuena
    save("geode.wav", mix(
        tone(1568, 0.8, 7, 0.28, BELL), tone(2349, 0.8, 7, 0.24, BELL),
        tone(3136, 0.9, 6, 0.2, BELL), tone(4186, 0.6, 9, 0.1, BELL),
        offsets=[0.0, 0.05, 0.1, 0.16],
    ))

    # Daño: golpe sordo + crujido
    save("hurt.wav", mix(
        sweep(120, 45, 0.3, 9, 0.7),
        lowpass(noise(0.25, 14, 0.6, seed=6), 0.12),
    ))

    # Escudo que absorbe: chasquido metálico
    save("shield.wav", mix(
        tone(620, 0.5, 11, 0.4, METAL), tone(930, 0.35, 16, 0.2, METAL),
        noise(0.02, 200, 0.3, seed=8),
    ))

    # Aviso de peligro (roca que cae, ataque de Gea): retumbo corto que crece
    save("warn.wav", mix(
        swell(lowpass(noise(0.55, 4, 0.7, seed=10), 0.04), 0.35),
        swell(sweep(70, 60, 0.55, 3, 0.35), 0.3),
    ))

    # Victoria: pequeña fanfarria
    save("win.wav", mix(
        tone(523, 0.25, 10, 0.3, WARM), tone(659, 0.25, 10, 0.3, WARM),
        tone(784, 0.25, 10, 0.3, WARM),
        tone(1047, 1.1, 3.5, 0.32, WARM), tone(659, 1.1, 3.5, 0.18, WARM), tone(784, 1.1, 3.5, 0.18, WARM),
        tone(262, 1.2, 3, 0.2, WARM),
        offsets=[0.0, 0.11, 0.22, 0.34, 0.34, 0.34, 0.34],
    ))

    # Derrota: notas que bajan
    save("lose.wav", mix(
        tone(440, 0.4, 6, 0.3, WARM), tone(392, 0.4, 6, 0.3, WARM),
        tone(349, 0.4, 6, 0.3, WARM), tone(262, 1.0, 3, 0.3, WARM),
        tone(131, 1.0, 3, 0.2, WARM),
        offsets=[0.0, 0.22, 0.44, 0.66, 0.66],
    ))

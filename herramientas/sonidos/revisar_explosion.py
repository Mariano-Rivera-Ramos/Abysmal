"""Mide en un WAV lo que Mariano ya ha corregido en las explosiones. Uso:

    python revisar_explosion.py sonido.wav [...] [--golpe 0.860] [--silencio 0.815 0.860]

--golpe: segundo en que revienta (si falta, el instante más fuerte). --silencio: tramo que debe ser cero exacto.
No dice si suena bien: eso lo decide quien escucha.
"""
import argparse
import sys

import numpy as np
from scipy.ndimage import median_filter
from scipy.signal import butter, sosfilt
from sfxlib import wav

NOTA_MAX_DB = 40.0    # Las rechazadas por sonar a xilófono dan de 58 a 66; las aceptadas, por debajo de 31.
CUERPO_MIN = 0.12     # Parte de la energía del golpe entre 80 y 200 Hz; por debajo solo avisa: el torpedo aprobado baja de ahí.
AGUDO_MAX = 0.05      # Parte de la energía total por encima de 4 kHz: más ya suena a aire, no a agua.

MOVIL_MIN_DB = -24.0  # Lo que llega a un altavoz de móvil. La primera mina, «casi no se oye», daba -28 dB y 0,1 s;
MOVIL_MIN_S = 0.4     # las explosiones aceptadas, de -20 a -14 dB y más de 0,5 s.
OIBLE_DB = -35.0      # Por debajo ya no se distingue en un móvil.
TRAMO_S = 0.05


def leer(ruta):
    x, formato = wav.read(ruta)
    return x.mean(axis=1), formato["rate"]


def energia(x, sr, bajo, alto):
    p = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / sr)
    return p[(f >= bajo) & (f < alto)].sum() / (p.sum() + 1e-20)


def en_movil(x, sr):
    """Nivel máximo y segundos audibles sin los graves que un altavoz pequeño no reproduce."""
    x = sosfilt(butter(4, 250, "highpass", fs=sr, output="sos"), x)
    n = round(TRAMO_S * sr)
    db = 20 * np.log10(np.sqrt(np.mean(x[:len(x) // n * n].reshape(-1, n) ** 2, axis=1)) + 1e-9)
    return db.max(), np.sum(db > OIBLE_DB) * TRAMO_S


def seguidas(x, sr, cada=0.6, veces=8):
    """Cuántos dB sube cada golpe, en un móvil, sobre lo que aún suena de los anteriores. Con 4 o 5 Mariano los perdía."""
    paso, ventana = round(cada * sr), round(0.12 * sr)
    suma = np.zeros(paso * (veces - 1) + len(x))
    for i in range(veces):
        suma[i * paso:i * paso + len(x)] += x
    suma = sosfilt(butter(4, 250, "highpass", fs=sr, output="sos"), suma)
    potencia = lambda a: np.mean(suma[a:a + ventana] ** 2) + 1e-12
    return np.mean([10 * np.log10(potencia(i * paso) / potencia(i * paso - ventana)) for i in range(veces // 2, veces)])


def nota_suelta(x, sr):
    """Cuánto sobresale la nota más marcada sobre lo que la rodea, y cuál es."""
    n = sr // 4
    peor = (-99.0, 0.0, 0.0)
    limite = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12) - 25
    for i in range(0, len(x) - n, n // 2):
        trozo = x[i:i + n]
        if 20 * np.log10(np.sqrt(np.mean(trozo ** 2)) + 1e-12) < limite:
            continue
        db = 20 * np.log10(np.abs(np.fft.rfft(trozo * np.hanning(n))) + 1e-9)
        f = np.fft.rfftfreq(n, 1 / sr)
        sobra = db - median_filter(db, 61)
        zona = (f > 350) & (f < 6000) & (db > db.max() - 40)
        if zona.any():
            k = np.argmax(np.where(zona, sobra, -99))
            peor = max(peor, (sobra[k], f[k], i / sr))
    return peor


def revisar(ruta, golpe, silencio):
    x, sr = leer(ruta)
    fallos = []
    if golpe is None:
        golpe = np.argmax(np.abs(x)) / sr
    g = round(golpe * sr)
    if silencio:
        a, b = (round(t * sr) for t in silencio)
        pico = np.abs(x[a:b]).max()
        if pico > 0:
            fallos.append(f"el silencio no es cero: llega a {20 * np.log10(pico):.0f} dB")
        if np.abs(x[b:b + round(0.003 * sr)]).max() < 0.02:
            fallos.append("el estallido no empieza justo al acabar el silencio")
    cuerpo = energia(x[g:g + round(0.25 * sr)], sr, 80, 200)
    agudo = energia(x, sr, 4000, sr / 2)
    nivel, segundos = en_movil(x, sr)
    nota, hz, t = nota_suelta(x[g + round(0.1 * sr):], sr)
    if nivel < MOVIL_MIN_DB or segundos < MOVIL_MIN_S:
        fallos.append(f"en un móvil casi no se oye: por encima de 250 Hz da {nivel:.0f} dB durante {segundos:.1f} s")
    if agudo > AGUDO_MAX:
        fallos.append("demasiado agudo para sonar bajo el agua")
    if nota > NOTA_MAX_DB:
        fallos.append(f"se oye una nota suelta de {hz:.0f} Hz a los {golpe + 0.1 + t:.2f} s")
    print(f"{ruta}: golpe {golpe:.3f} s, cuerpo {cuerpo:.0%}, agudo {agudo:.1%}, nota {nota:.0f} dB ({hz:.0f} Hz), "
          f"móvil {nivel:.0f} dB y {segundos:.1f} s, "
          f"ocho seguidas {seguidas(x[g:], sr):.0f} dB, pico {20 * np.log10(np.abs(x).max() + 1e-12):.1f} dB")
    if cuerpo < CUERPO_MIN:
        print("  OJO: poco cuerpo entre 80 y 200 Hz, en altavoces pequeños se puede perder")
    for fallo in fallos:
        print(f"  FALLO: {fallo}")
    return not fallos


if __name__ == "__main__":
    p = argparse.ArgumentParser(description="Mide una explosión submarina")
    p.add_argument("wav", nargs="+")
    p.add_argument("--golpe", type=float)
    p.add_argument("--silencio", type=float, nargs=2)
    a = p.parse_args()
    sys.exit(0 if all([revisar(r, a.golpe, a.silencio) for r in a.wav]) else 1)

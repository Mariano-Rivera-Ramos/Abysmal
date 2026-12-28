"""Página para escuchar sonidos en el móvil y anotar qué cambiar: python pagina.py <pagina.json> <salida.html>.

Necesita ffmpeg y el entorno de preparar.sh, con $SFX en PYTHONPATH.

pagina.json, con las rutas desde su carpeta:
    {"titulo": "Batis, ronda 4", "color": "#ff9a4d", "boton": "Disparar", "grupos": [{"nombre": "Por tamaño", "sonidos": [
        {"nombre": "Cañón pesado", "nota": "Radio de 16,5 m.", "wav": "wav/canon_0?.wav"}]}]}

`wav` y `antes` (la ronda anterior, para comparar) son patrones: cada archivo es una variante. Por sonido, además:
`db` volumen según el tamaño, `dbAntes` el de `antes` si es otro, `bola` píxeles del dibujo, `golpe` segundos hasta el estallido,
`bucle` si suena sin parar.

`batalla`, opcional, añade un panel que los toca mezclados con las voces y la distancia del juego:
    {"nota": "Muchas a la vez.", "opciones": [{"nombre": "Los nuevos", "antes": false, "bandos": {"Batis": [["Cañón pesado", 9], ["Torpedo", 1]]}}]}
Cada pareja es un sonido de `grupos` y con qué frecuencia sale. `antes` usa los de la ronda anterior.
Para eso, cada sonido lleva `metros` (hasta dónde se oye entero) y `disparo` (va al bus Disparos), como en su `datos/sonidos/*.tres`.
"""
import base64
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from sfxlib import wav

OPCIONALES = {'db': 0, 'bola': 32, 'golpe': 0.0, 'bucle': False, 'metros': 500, 'disparo': False}
# Segundos de más a cada lado de un bucle, muy por encima del hueco del MP3 (unos 0,05).
MARGEN_BUCLE = 0.25


def variantes(carpeta, patron, bucle, audios):
    """`audios` guarda cada archivo una sola vez, aunque lo usen varios sonidos: las tomas son números en esa lista."""
    rutas = sorted(carpeta.glob(patron))
    if not rutas:
        raise SystemExit(f'no hay WAV en {carpeta / patron}')
    tomas, picos, vueltas = [], [], []
    for ruta in rutas:
        x, formato = wav.read(ruta)
        vueltas.append(len(x) / formato['rate'])
        # El MP3 añade un hueco al principio y al final. Con el bucle repetido un poco más allá de su final, la plantilla da la
        # vuelta por dentro y no lo toca: pesa ocho veces menos que un WAV.
        repite = ['-stream_loop', '-1', '-t', str(vueltas[-1] + 2 * MARGEN_BUCLE)] if bucle else []
        if (ruta.resolve(), bucle) not in audios:
            audio = subprocess.run(['ffmpeg', '-v', 'error', *repite, '-i', ruta, '-b:a', '128k', '-f', 'mp3', '-'], check=True, capture_output=True).stdout
            audios[ruta.resolve(), bucle] = base64.b64encode(audio).decode()
        tomas.append(list(audios).index((ruta.resolve(), bucle)))
        x = np.abs(x).max(axis=1)
        picos.append([round(100 * float(tramo.max()) ** 0.7) for tramo in np.array_split(x, 110)])
    return {'tomas': tomas, 'picos': picos, 'vueltas': vueltas}


def main(entrada, salida):
    carpeta = entrada.resolve().parent
    datos = {'boton': 'Disparar', 'color': '#ff9a4d', **json.loads(entrada.read_text())}
    nombres = [s['nombre'] for grupo in datos['grupos'] for s in grupo['sonidos']]
    if len(set(nombres)) < len(nombres):
        raise SystemExit('hay nombres repetidos: en las notas de Mariano no se sabría de cuál habla')
    con_antes = {s['nombre'] for grupo in datos['grupos'] for s in grupo['sonidos'] if 'antes' in s}
    opciones = datos.get('batalla', {}).get('opciones', [])
    for opcion in opciones:
        if opcion['bandos'].keys() != opciones[0]['bandos'].keys():
            raise SystemExit('batalla: todas las opciones necesitan los mismos bandos')
        for nombre, _ in sum(opcion['bandos'].values(), []):
            if nombre not in (con_antes if opcion.get('antes') else nombres):
                raise SystemExit(f'batalla: falta el sonido «{nombre}», o su `antes`')
    audios = {}
    for grupo in datos['grupos']:
        for i, s in enumerate(grupo['sonidos']):
            s = {**OPCIONALES, **s}
            s.update(variantes(carpeta, s.pop('wav'), s['bucle'], audios))
            if 'antes' in s:
                s['antes'] = variantes(carpeta, s['antes'], s['bucle'], audios)
            grupo['sonidos'][i] = s
    html = (Path(__file__).parent / 'plantilla.html').read_text().replace('__TITULO__', datos['titulo']).replace('__COLOR__', datos['color'])
    salida.write_text(html.replace('__DATOS__', json.dumps({**datos, 'audios': list(audios.values()), 'margen': MARGEN_BUCLE}, ensure_ascii=False).replace('</', '<\\/')))
    print(f'{salida}: {salida.stat().st_size / 1e6:.1f} MB')


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(Path(sys.argv[1]), Path(sys.argv[2]))

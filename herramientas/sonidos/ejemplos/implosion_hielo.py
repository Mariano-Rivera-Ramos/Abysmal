"""Implosión de Hadal: la succión y el colapso ya hechos, con hielo y metal grabados al romperse.

Antes, la base como paquete propio:
    $PY explosiones.py base <implosion_hadal.py> /tmp/base-hadal --variaciones 3 --ajuste FRACTURE_BALANCE=0.35
    sfx samples --add /tmp/base-hadal --licence own --pack base-hadal
Después del render, en este orden. Todo pasa por la misma agua: si solo se tapa el hielo, parecen dos audios:
    $PY explosiones.py tapar <render> implosion_hielo --subir 4.5
    $PY explosiones.py callar <render> implosion_hielo 0.815 0.860
"""
import sys

from explosiones import fracturas, tomas
from sfxkit import clip, rec, save, sound, take

D, E = 'fsd50k-dev', 'fsd50k-eval'
# Los marca el efecto visual con el flak mediano a bocajarro (implosion_helada.gd).
ESTALLIDO = 0.860
DURACION = 4.86  # Cuando se apagan los últimos copos.

hielo = (tomas(E, '135445', (0.077, 0.259, 0.346, 0.434, 0.587)) + tomas(E, '135446', (0.972, 1.152, 3.154))
         + tomas(E, '119452', (0.575, 0.692)) + tomas(D, '262634', (0.921, 0.409), gain=4))
metal = tomas(D, '378558', (0.779, 0.920, 1.322, 1.648)) + tomas(E, '422623', (0.852, 1.012))

capas = [rec('base-hadal', [take(f'implosion_hadal_{i:02d}') for i in (1, 2, 3)], 0.0, DURACION, env=clip(DURACION, 0.0, 0.6))]
# La primera placa cede con el golpe todavía encima; nada empieza antes, o rompería el silencio.
capas += fracturas(metal, ESTALLIDO + 0.10, 3.4, 5, semilla=7, cents=-2100, gain=-3, corte=900, largo=0.9)
capas += fracturas(hielo, ESTALLIDO + 0.16, 4.3, 13, semilla=11, cents=-1500, gain=12, corte=900)

save(sys.argv[1], 'Implosión de Hadal con hielo real', [
    sound('implosion_hielo', 'impact', 'El agua se cierra en un punto, calla y colapsa; el metal helado se parte.', capas,
          variants=3, peak_at=ESTALLIDO + 0.04)],
     channels=1, level={'limit_db': 1})  # Con más, el limitador aplasta el colapso y la succión queda por encima.

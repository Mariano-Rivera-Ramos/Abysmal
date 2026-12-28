"""Explosión de Batis: detonación que se abre y agua hirviendo alrededor. Sin metal: a Mariano le sonaba a martillos."""
import sys

from explosiones import BAJO_AGUA, burbuja, frente, golpe, hervor, rugido, tomas
from sfxkit import rumble, save, sound

D = 'fsd50k-dev'

capas = (frente(0.0, gain=-4, corte=1200) + golpe(0.0, alto=118, bajo=32, largo=1.3, gain=-2)
         + rugido(0.0, abre=1000, largo=2.4, gain=10) + burbuja(0.10, crece=0.75, tono=58, gain=-10)
         + [rumble(0.05, 380, 4.2, gain=-9, attack=0.05)])
# La masa de agua que hierve y tarda en calmarse, y su fondo grave. Solo calderos: el cazo sonaba a disco metálico.
capas += hervor(tomas(D, '415893', (1.0, 6.0, 11.0)), 0.15, 5.4, gain=10.5, cents=-1700, corte=900)
capas += hervor(tomas(D, '415892', (2.0, 6.0, 9.0)), 0.30, 5.0, gain=7.5, cents=-2400, corte=600, sube=0.5)

save(sys.argv[1], 'Explosión de Batis', [
    sound('batis', 'impact', 'Golpe, rugido del gas y agua que hierve hasta calmarse.', capas, chain=BAJO_AGUA, variants=3,
          vary={'pitch_cents': 110, 'time_pct': 5, 'gain_db': 1.0})], channels=1, level={'limit_db': 3})

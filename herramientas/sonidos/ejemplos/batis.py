"""Explosión de Batis: detonación que se abre y agua hirviendo alrededor. Sin metal: a Mariano le sonaba a martillos."""
import sys

from explosiones import burbuja, frente, golpe, hervor, rugido, tomas
from sfxkit import rumble, save, sound

D, E = 'fsd50k-dev', 'fsd50k-eval'

capas = (frente(0.0, gain=-4, corte=3400) + golpe(0.0, alto=135, bajo=34, largo=1.3, gain=-2)
         + rugido(0.0, abre=1900, largo=3.0, gain=1) + burbuja(0.10, crece=0.75, tono=58, gain=-10)
         + [rumble(0.05, 380, 4.2, gain=-9, attack=0.05)])
# El hervor violento pegado al calor, la masa de agua que tarda en calmarse y su fondo grave.
# Grabaciones elegidas por no resonar: muchas cacerolas dejan una nota metálica.
capas += hervor(tomas(E, '353111', (1.0, 6.0, 11.0)), 0.06, 2.8, gain=4, cents=-700, corte=2600, sube=0.15)
capas += hervor(tomas(D, '415893', (1.0, 6.0, 11.0)), 0.15, 5.4, gain=8, cents=-1200, corte=2000)
capas += hervor(tomas(D, '415892', (2.0, 6.0, 9.0)), 0.30, 5.0, gain=6, cents=-2200, corte=900, sube=0.5)

save(sys.argv[1], 'Explosión de Batis', [
    sound('batis', 'impact', 'Golpe, rugido del gas y agua que hierve hasta calmarse.', capas, variants=3,
          vary={'pitch_cents': 110, 'time_pct': 5, 'gain_db': 1.0})], channels=1, level={'limit_db': 3})

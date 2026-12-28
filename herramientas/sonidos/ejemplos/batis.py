"""Explosiones de Batis: detonación que se abre y agua hirviendo alrededor. Sin metal: a Mariano le sonaba a martillos.

Una por efecto visual, con sus tiempos a bocajarro (impacto.gd y explosion.gd).
"""
import sys

from explosiones import BAJO_AGUA, burbuja, frente, golpe, hervor, rugido, tomas
from sfxkit import rumble, save, sound

D, E = 'fsd50k-dev', 'fsd50k-eval'


def batis(nombre, que, bola, final, alto, bajo, comprime=None):
    """`bola`: segundos hasta que se borra la nube. `final`: hasta que el agua se calma. `comprime`: cuándo empieza a cerrarse el gas."""
    capas = (frente(0.0, gain=-8, corte=600) + golpe(0.0, alto=alto, bajo=bajo, largo=min(1.3, 0.75 * bola), gain=-2)
             + rugido(0.0, abre=1000, largo=bola, gain=10) + [rumble(0.05, 380, 0.8 * final, gain=-9, attack=0.05)])
    if comprime:
        # Las burbujas sueltas siguen después: el cierre se apaga con ellas.
        capas += burbuja(0.10, crece=comprime / 1.15, tono=0.5 * alto, gain=-10,
                         cierre=(comprime - 0.10, bola - 0.10, 0.85 * final))
    # Agua de rápidos, que bajada de tono hierve. Ningún caldero: a -1700 cents su pared resuena en 415 Hz y suena a aluminio golpeado.
    capas += hervor(tomas(E, '82084', (0.5, 3.5, 7.0)), 0.15, final - 0.15, gain=6, cents=-1700, corte=900)
    capas += hervor(tomas(D, '349067', (2.0, 8.0, 14.0)), 0.30, final - 0.30, gain=3, cents=-2400, corte=600, sube=0.5)
    # Sin variar el tiempo: el efecto visual dura siempre lo mismo.
    return sound(nombre, 'impact', que, capas, chain=BAJO_AGUA, variants=3, vary={'pitch_cents': 110, 'gain_db': 1.0})


save(sys.argv[1], 'Explosiones de Batis', [
    # Un cañonazo no lleva burbuja de gas (biblia, armas): chispazo y vapor, que sube 2,5 s.
    batis('batis_canon_ligero', 'Cañonazo de 12 m en el casco: golpe corto y vapor.', bola=1.45, final=2.6, alto=118, bajo=36),
    batis('batis_canon_pesado', 'Cañonazo de 16,5 m: el mismo, más grave.', bola=1.51, final=2.6, alto=104, bajo=32),
    batis('batis_torpedo', 'Torpedo: el gas se abre, se comprime y el agua hierve.', bola=2.77, final=5.4, alto=118, bajo=32, comprime=1.61),
    batis('batis_derribo', 'Torpedo reventado antes de llegar: pequeño y corto.', bola=1.26, final=2.2, alto=145, bajo=46, comprime=0.73),
    batis('batis_aliento', 'Donde choca el Aliento: la misma, mucho mayor.', bola=3.70, final=7.2, alto=104, bajo=28, comprime=2.15),
], channels=1, level={'limit_db': 3})

"""Mina pesada: explosión compartida. Según la biblia, carga grande y lenta, mucha onda, sin metal si revienta en agua libre."""
import sys

from explosiones import burbuja, frente, golpe
from sfxkit import lp, noise, rumble, save, sound

capas = frente(0.0, gain=-7) + golpe(0.0, alto=125, bajo=32, largo=1.5) + burbuja(0.05, crece=1.0, tono=52, gain=-5)
capas += [
    # La onda pasa de largo y vuelve apagada desde las paredes.
    rumble(0.03, 260, 3.6, gain=-8, attack=0.05),
    noise(0.62, 1.3, 'brown', env=[[0, 0], [0.09, 1, 'cos'], [1.3, 0, 'cos']], filt=lp(420), gain=-15),
]

save(sys.argv[1], 'Mina pesada', [
    sound('mina', 'impact', 'Golpe seco y enorme; la burbuja empuja, se cierra una vez y se deshace.', capas, variants=3,
          vary={'pitch_cents': 90, 'time_pct': 5, 'gain_db': 1.0}, peak_at=0.03)], channels=1, level={'limit_db': 2})

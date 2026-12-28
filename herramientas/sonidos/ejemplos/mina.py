"""Mina pesada: explosión compartida. Según la biblia, carga grande y lenta, mucha onda, sin metal si revienta en agua libre."""
import sys

from explosiones import BAJO_AGUA, burbuja, frente, golpe, rugido
from sfxkit import lp, noise, rumble, save, sound

capas = (frente(0.0, gain=-5, corte=1000) + golpe(0.0, alto=108, bajo=30, largo=1.8, gain=3) + rugido(0.0, abre=1000, largo=3.4, gain=12)
         + burbuja(0.05, crece=1.2, tono=56, gain=-9))
capas += [
    # La onda pasa de largo y vuelve apagada desde las paredes.
    rumble(0.03, 420, 5.5, gain=-13, attack=0.05),
    noise(0.80, 2.6, 'brown', env=[[0, 0], [0.12, 1, 'cos'], [2.6, 0, 'cos']], filt=lp(700), gain=-7),
]

save(sys.argv[1], 'Mina pesada', [
    sound('mina', 'impact', 'Golpe seco y enorme; la burbuja empuja, se cierra una vez y se deshace.', capas, chain=BAJO_AGUA, variants=3, peak_at=0.08,
          vary={'pitch_cents': 90, 'time_pct': 5, 'gain_db': 1.0})], channels=1, level={'limit_db': 3})

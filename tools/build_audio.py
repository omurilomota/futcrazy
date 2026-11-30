"""Regera as gravações de `assets/audio/` a partir das fontes CC0 do Freesound.

Uso:
    python3 tools/build_audio.py            # grava em assets/audio
    python3 tools/build_audio.py <dir>      # grava em outro diretório

Requisitos: Python 3, `numpy` e `soundfile` (`pip install numpy soundfile`).

Cada linha de `SRC` é uma gravação original (preview em MP3, baixado uma vez
para o cache) e o trecho usado pelo jogo é recortado, normalizado e, quando é
ambiência, costurado em loop. A origem, o autor e a licença de cada uma estão
em `docs/AUDIO_ASSETS.md`; se trocar um arquivo aqui, atualize aquele documento.
"""

import os
import sys
import urllib.request

import numpy as np
import soundfile as sf

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEST = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "assets", "audio")
SR = 44100
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
CACHE = os.path.join(ROOT, ".preview", "sfx")

os.makedirs(DEST, exist_ok=True)
os.makedirs(CACHE, exist_ok=True)

SRC = {
    "kick": (555042, "https://cdn.freesound.org/previews/555/555042_11910076-hq.mp3"),
    "bounce": (662258, "https://cdn.freesound.org/previews/662/662258_4980667-hq.mp3"),
    "hit": (517744, "https://cdn.freesound.org/previews/517/517744_9996727-hq.mp3"),
    "slide": (390371, "https://cdn.freesound.org/previews/390/390371_7074051-hq.mp3"),
    "whoosh": (719637, "https://cdn.freesound.org/previews/719/719637_15601358-hq.mp3"),
    "whistle": (538422, "https://cdn.freesound.org/previews/538/538422_11966684-hq.mp3"),
    "goal": (346689, "https://cdn.freesound.org/previews/346/346689_2104797-hq.mp3"),
    "crowd": (39733, "https://cdn.freesound.org/previews/39/39733_190760-hq.mp3"),
    "event": (705658, "https://cdn.freesound.org/previews/705/705658_2305630-hq.mp3"),
    "ui": (876009, "https://cdn.freesound.org/previews/876/876009_19205925-hq.mp3"),
    "moon": (726319, "https://cdn.freesound.org/previews/726/726319_5905747-hq.mp3"),
    "rumble": (444422, "https://cdn.freesound.org/previews/444/444422_8522109-hq.mp3"),
}


def load(name):
    path = os.path.join(CACHE, name + ".mp3")
    if not os.path.exists(path):
        req = urllib.request.Request(SRC[name][1], headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=90) as response, open(path, "wb") as out:
            out.write(response.read())
    data, sr = sf.read(path, always_2d=True)
    mono = data.mean(axis=1)
    if sr != SR:  # reamostragem linear: suficiente para efeitos curtos
        n = int(round(len(mono) * SR / sr))
        mono = np.interp(np.linspace(0, len(mono) - 1, n), np.arange(len(mono)), mono)
    return mono.astype(np.float64)


def fade(x, ms=6.0):
    n = min(len(x) // 2, max(1, int(SR * ms / 1000.0)))
    w = np.linspace(0.0, 1.0, n)
    y = x.copy()
    y[:n] *= w
    y[-n:] *= w[::-1]
    return y


def norm(x, peak_db=-1.5):
    p = np.max(np.abs(x)) + 1e-12
    return x * (10 ** (peak_db / 20.0) / p)


def loudest(x, window):
    """Amostra inicial do trecho mais alto de duração `window` (segundos)."""
    w = int(window * SR)
    if len(x) <= w:
        return 0
    hop = max(1, int(SR * 0.02))
    best, best_i = -1.0, 0
    for i in range(0, len(x) - w, hop):
        energy = float(np.sum(x[i : i + w] ** 2))
        if energy > best:
            best, best_i = energy, i
    return best_i


def loop_slice(x, seconds, fade_s=0.35):
    """Loop sem estalo: a cauda cruza com o material logo depois do corte."""
    n = int(seconds * SR)
    f = int(fade_s * SR)
    body = x[:n].copy()
    tail = x[n : n + f].copy()
    if len(tail) < f:
        return fade(norm(body, -6.0), 10.0)
    w = np.linspace(0.0, 1.0, f)
    body[-f:] = body[-f:] * (1.0 - w) + tail * w
    return norm(body, -6.0)


def save(name, x):
    sf.write(
        os.path.join(DEST, name + ".wav"),
        x.astype(np.float32),
        SR,
        subtype="PCM_16",
    )
    print("%-8s %5.2fs" % (name, len(x) / SR))


kick = load("kick")
save("kick", norm(fade(kick[int(0.005 * SR) : int(0.20 * SR)]), -1.0))

bounce = load("bounce")
b0 = loudest(bounce, 0.45)
window = bounce[b0 : b0 + int(0.42 * SR)]
if b0 > int(0.04 * SR):
    window = bounce[b0 - int(0.04 * SR) : b0 + int(0.38 * SR)]
save("bounce", norm(fade(window), -1.5))

hit = load("hit")
save("hit", norm(fade(hit[int(0.40 * SR) : int(0.82 * SR)]), -1.5))

slide = load("slide")
save("slide", norm(fade(slide[int(0.04 * SR) : int(1.85 * SR)]), -3.0))

whoosh = load("whoosh")
save("whoosh", norm(fade(whoosh[: int(0.48 * SR)]), -3.0))

whistle = load("whistle")
save("whistle", norm(fade(whistle[: int(0.38 * SR)]), -2.0))
# mesma gravação, corte curto: "apitada" da contagem regressiva
toot = whistle[int(0.035 * SR) : int(0.20 * SR)]
save("toot", norm(fade(toot), -2.0))

goal = load("goal")
g0 = loudest(goal, 3.0)
save("goal", fade(goal[g0 : g0 + int(3.4 * SR)], 12.0))

crowd = load("crowd")
# miolo da gravação (sem locução) virando ambiência de 24 s em loop
c0 = int(40 * SR)
save("crowd", loop_slice(crowd[c0 : c0 + int(30 * SR)], 24.0))

event = load("event")
save("event", norm(fade(event[int(0.45 * SR) : int(1.95 * SR)]), -3.0))

ui = load("ui")
save("ui", norm(fade(ui[: int(0.24 * SR)]), -8.0))

moon = load("moon")
m0 = loudest(moon, 3.0)
save("moon", norm(fade(moon[m0 : m0 + int(3.2 * SR)], 40.0), -4.0))

rumble = load("rumble")
r0 = loudest(rumble, 2.4)
save("rumble", norm(fade(rumble[r0 : r0 + int(2.6 * SR)], 40.0), -4.0))

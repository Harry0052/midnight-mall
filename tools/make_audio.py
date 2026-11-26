"""Renders every sound in assets/audio for Midnight Mall.

All audio is synthesised from scratch by tools/audiokit.py (no samples, no
third-party recordings), so it is original and reproducible:

    python3 tools/make_audio.py          # needs numpy, scipy, soundfile

Sound effects are 16-bit mono WAV; the two music loops are stereo Ogg Vorbis.
The four layers the blueprint asks for: tap (interface), success (sales,
placing, winning), failure (refusals, a customer giving up, losing) and
ambience (the planning tune and the faster rush tune).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

import audiokit as ak

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
KEY = 69  # A4 - the music is in A minor, so every chime agrees with it
fx = ak.SFX(key=KEY, voice="kalimba", scale="minor")
low = ak.SFX(key=KEY - 12, voice="marimba", scale="minor")
bell = ak.SFX(key=KEY + 12, voice="bell", scale="minor")
chip = ak.SFX(key=KEY, voice="chip", scale="minor")


def mono(parts):
    return ak._mono(parts)


SOUNDS = {
    # --- interface (tap layer)
    "tap": (low.tap(), dict(loud_db=-19)),
    "back": (low.back(), dict(loud_db=-19)),
    "toggle_on": (low.toggle(True), dict(loud_db=-19, max_len=0.25)),
    "toggle_off": (low.toggle(False), dict(loud_db=-19, max_len=0.25)),
    "pick": (fx.pop(2), dict(loud_db=-19, max_len=0.25)),
    "lights": (mono([(fx.tick(), 0.0, 0.0), (bell.chime(4), 0.03, -6.0)]), dict(loud_db=-19, max_len=0.4, verb=0.15)),
    # --- running the mall (success layer)
    "place": (mono([(low.thud(), 0.0, 0.0), (fx.pop(0), 0.04, -2.0), (bell.chime(2), 0.1, -4.0)]), dict(loud_db=-16, max_len=0.7, verb=0.2)),
    "buy": (mono([(bell.coin(), 0.0, 0.0), (low.thud(), 0.02, -6.0)]), dict(loud_db=-17, verb=0.15)),
    "coin": (bell.coin(), dict(loud_db=-21, verb=0.1)),
    "upgrade": (bell.unlock(), dict(loud_db=-16, verb=0.25)),
    "help": (mono([(chip.whoosh(True), 0.0, -2.0), (bell.chime(4), 0.08, -2.0)]), dict(loud_db=-16, max_len=0.6, verb=0.15)),
    "doors": (mono([(bell.chime(0), 0.0, 0.0), (bell.chime(2), 0.16, -1.0), (bell.chime(4), 0.32, -1.0), (bell.chime(7), 0.48, 0.0)]), dict(loud_db=-15, max_len=1.4, verb=0.35)),
    "closing": (mono([(bell.chime(7), 0.0, 0.0), (bell.chime(4), 0.2, -1.0), (bell.chime(0), 0.4, 0.0)]), dict(loud_db=-15, max_len=1.4, verb=0.35)),
    "phase": (fx.whoosh(False), dict(loud_db=-23, max_len=0.5, verb=0.3)),
    "duck": (mono([(low.boing(), 0.0, 0.0)]), dict(loud_db=-21, max_len=0.5)),
    "win": (bell.win(), dict(loud_db=-14, verb=0.3)),
    # --- trouble (failure layer: gentle)
    "nope": (low.error(), dict(loud_db=-22, max_len=0.3)),
    "alert": (chip.warning(), dict(loud_db=-20, max_len=0.6)),
    "gave_up": (low.squish(), dict(loud_db=-22, max_len=0.4)),
    "lose": (low.lose(), dict(loud_db=-16, verb=0.25)),
}

# Ambience: a creeping, cute music-box tune for planning...
THEME = dict(
    bpm=96, root=45, mode="minor", bars=16, seed=1212, prog=[0, 5, 3, 4, 0, 5, 2, 4],
    reverb=dict(decay=1.6, bright=0.5, wet_db=-10), peak_db=-5.0,
    tracks=[
        dict(type="pad", gain=-27, send=0.5, kw=dict(cutoff=1200.0)),
        dict(type="bass", pattern="rootfifth", gain=-15),
        dict(type="arp", inst="bell", pattern="broken8", gain=-22, oct=1, send=0.35),
        dict(type="melody", inst="kalimba", style="calm", gain=-17, oct=1, send=0.3),
        dict(type="drums", pattern="shaker", gain=-22),
    ],
)
# ...and a busier one for the rush.
RUSH = dict(
    bpm=128, root=45, mode="minor", bars=16, seed=1313, prog=[0, 3, 4, 0, 5, 3, 6, 4],
    reverb=dict(decay=1.0, bright=0.6, wet_db=-13), peak_db=-5.0,
    tracks=[
        dict(type="pad", gain=-29, send=0.4, kw=dict(cutoff=1600.0)),
        dict(type="bass", pattern="octave", gain=-14),
        dict(type="arp", inst="chip", pattern="broken16", gain=-24, oct=1, send=0.2),
        dict(type="melody", inst="marimba", style="busy", gain=-17, oct=1, send=0.25),
        dict(type="drums", pattern="bounce", gain=-19),
    ],
)


def main():
    os.makedirs(OUT, exist_ok=True)
    print(f"{'sound':16s} {'sec':>5s} {'peak':>7s} {'rms':>7s} {'centroid':>9s}")
    for name, (raw, opts) in SOUNDS.items():
        x = ak.finish_sfx(raw, **opts)
        assert np.isfinite(x).all() and len(x) > 200, name
        ak.save_wav(os.path.join(OUT, name + ".wav"), x)
        st = ak.stats(x)
        print(f"{name:16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")
    for track, spec in (("theme", THEME), ("rush", RUSH)):
        song = ak.Song(spec).render()
        assert np.isfinite(song).all()
        ak.save_ogg(os.path.join(OUT, track + ".ogg"), song)
        st = ak.stats(song)
        print(f"{track + ' (music)':16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")


if __name__ == "__main__":
    main()

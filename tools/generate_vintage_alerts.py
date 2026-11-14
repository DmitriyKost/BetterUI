#!/usr/bin/env python3
"""Generate original BetterUI vintage alert auditions from waveforms and noise.

Python standard library synthesizes deterministic mono PCM; ffmpeg encodes
Vorbis previews. No samples, soundfonts, downloaded assets or AI service used.
"""
import argparse
import array
import hashlib
import html
import json
import math
from pathlib import Path
import random
import shutil
import subprocess
import sys
import wave

RATE = 44100
TAU = 2 * math.pi
CLIPS = (
    ("triple-threat-01-brass-register", 1.08, "Brass register", "Low drawer clunk, a bright brass bell, then a small latch click."),
    ("triple-threat-02-bright-register", 0.96, "Bright register", "Sharper mechanism and a higher bell, for cutting through combat."),
    ("triple-threat-03-double-ding", 1.24, "Double ding", "A mechanical catch followed by two distinct metallic bell strikes."),
    ("jackpot-01-small-payout", 1.66, "Small payout", "One bell and a compact scatter of coins into a metal tray."),
    ("jackpot-02-bell-and-coins", 1.94, "Bell and coins", "Two bell strikes with a denser rolling mechanical coin payout."),
    ("jackpot-03-clockwork-win", 1.76, "Clockwork win", "Three mechanical ratchet clicks, a bell, and a short coin cascade."),
)


def add(samples, start, duration, signal):
    first = round(start * RATE)
    count = min(round(duration * RATE), len(samples) - first)
    for index in range(max(0, count)):
        t = index / RATE
        # Every physical excitation starts/ends continuously, including noise.
        attack = min(1, t / 0.0015)
        release = min(1, (count - index) / (RATE * 0.012))
        samples[first + index] += signal(t) * attack * release


def bell(samples, rng, start, pitch, strength=1, decay=0.24):
    modes = [(1, 1, 1), (2.706, 0.37, 0.61), (4.05, 0.17, 0.40), (5.43, 0.065, 0.24)]
    phases = [rng.uniform(-0.05, 0.05) for _ in modes]

    def tone(t):
        return strength * sum(
            level * math.exp(-t / (decay * damping))
            * math.sin(TAU * pitch * ratio * t + phase)
            for (ratio, level, damping), phase in zip(modes, phases)
        )
    add(samples, start, decay * 4.5, tone)


def mechanism(samples, rng, start, strength=0.5, pitch=180):
    previous = 0

    def clunk(t):
        nonlocal previous
        noise = rng.uniform(-1, 1)
        previous += 0.28 * (noise - previous)
        return strength * (0.65 * math.sin(TAU * pitch * t + 3 * math.exp(-t / 0.01))
                           * math.exp(-t / 0.022) + previous * math.exp(-t / 0.010))
    add(samples, start, 0.12, clunk)


def coins(samples, rng, start, count, span):
    for index in range(count):
        when = start + span * (index / max(1, count - 1)) ** 0.86 + rng.uniform(-0.009, 0.009)
        pitch = rng.uniform(1750, 2950)
        strength = rng.uniform(0.10, 0.22) * (1 - 0.35 * index / count)
        bell(samples, rng, when, pitch, strength, rng.uniform(0.025, 0.055))
        if index % 3 == 0:
            mechanism(samples, rng, when + 0.012, 0.08, rng.uniform(350, 700))


def synthesize(index, seconds):
    rng = random.Random(70291 + index)
    samples = [0.0] * round(seconds * RATE)
    if index < 3:
        mechanism(samples, rng, 0.015, 0.78, 155 + index * 35)
        mechanism(samples, rng, 0.065, 0.28, 560)
        pitch = (1240, 1640, 1390)[index]
        bell(samples, rng, 0.115, pitch, 0.82, 0.20 if index == 1 else 0.24)
        if index == 2:
            bell(samples, rng, 0.32, 1730, 0.68, 0.20)
        mechanism(samples, rng, 0.39 if index < 2 else 0.56, 0.14, 380)
    elif index == 3:
        mechanism(samples, rng, 0.015, 0.65, 185)
        bell(samples, rng, 0.10, 1320, 0.75, 0.21)
        coins(samples, rng, 0.26, 13, 0.91)
    elif index == 4:
        mechanism(samples, rng, 0.015, 0.55, 160)
        bell(samples, rng, 0.10, 1420, 0.72, 0.20)
        bell(samples, rng, 0.30, 1690, 0.57, 0.19)
        coins(samples, rng, 0.35, 24, 1.08)
    else:
        for when in (0.015, 0.09, 0.17):
            mechanism(samples, rng, when, 0.40, 420)
        bell(samples, rng, 0.25, 1510, 0.80, 0.24)
        coins(samples, rng, 0.40, 17, 0.87)
    # Remove DC/low rumble, then a mild nonlinear compression of transients.
    previous_input = previous_output = 0
    filtered = []
    coefficient = math.exp(-TAU * 90 / RATE)
    for sample in samples:
        output = coefficient * (previous_output + sample - previous_input)
        previous_input, previous_output = sample, output
        filtered.append(math.tanh(output * 1.6))
    rms = math.sqrt(sum(value * value for value in filtered) / len(filtered))
    peak = max(abs(value) for value in filtered)
    gain = min(10 ** (-19 / 20) / max(rms, 1e-12), 0.72 / max(peak, 1e-12))
    result = array.array("h", (round(value * gain * 32767) for value in filtered))
    assert max(abs(value) for value in result) < 32767
    return result


def main(clips=CLIPS, synthesizer=synthesize):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--wav-only", action="store_true", help="Do not require ffmpeg or create OGG previews")
    args = parser.parse_args()
    if not args.output_dir.parent.is_dir():
        parser.error("Output parent directory must already exist")
    if args.output_dir.exists():
        parser.error("Output directory already exists; use a new directory to preserve earlier auditions")
    ffmpeg = shutil.which("ffmpeg")
    if not args.wav_only and not ffmpeg:
        parser.error("ffmpeg is required for OGG previews; install it or use --wav-only")
    args.output_dir.mkdir()
    report, cards = [], []
    for index, (name, seconds, title, description) in enumerate(clips):
        pcm = synthesizer(index, seconds)
        # Repeating the synthesis must reproduce the exact PCM, not just similar audio.
        assert pcm == synthesizer(index, seconds)
        raw = pcm.tobytes()
        if sys.byteorder != "little":
            pcm.byteswap(); raw = pcm.tobytes(); pcm.byteswap()
        wav = args.output_dir / (name + ".wav")
        with wave.open(str(wav), "wb") as out:
            out.setnchannels(1); out.setsampwidth(2); out.setframerate(RATE); out.writeframes(raw)
        if not args.wav_only:
            subprocess.run([ffmpeg, "-v", "error", "-nostdin", "-n", "-i", str(wav),
                            "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "6",
                            str(wav.with_suffix(".ogg"))], check=True)
        peak = max(abs(value) for value in pcm) / 32768
        rms = math.sqrt(sum(value * value for value in pcm) / len(pcm)) / 32768
        entry = {"name": name, "duration": len(pcm) / RATE,
                 "peak_dbfs": round(20 * math.log10(peak), 2), "rms_dbfs": round(20 * math.log10(rms), 2),
                 "pcm_sha256": hashlib.sha256(raw).hexdigest()}
        report.append(entry)
        print(f"{name}: {entry['duration']:.2f}s, peak {entry['peak_dbfs']:.2f} dBFS, RMS {entry['rms_dbfs']:.2f} dBFS")
        file = wav.name if args.wav_only else wav.with_suffix(".ogg").name
        cards.append(f'<section><h2>{html.escape(name)}</h2><p>{html.escape(description)}</p>'
                     f'<audio controls preload="none" src="{html.escape(file)}"></audio></section>')
    (args.output_dir / "levels.json").write_text(json.dumps(report, indent=2) + "\n")
    (args.output_dir / "index.html").write_text(
        '<!doctype html><html lang="en"><meta charset="utf-8"><title>BetterUI vintage alert auditions</title>'
        '<style>body{background:#171717;color:#eee;font:16px sans-serif;max-width:850px;margin:40px auto;padding:0 20px}'
        'section{border-top:1px solid #555;padding:12px 0}h2{font-size:18px;color:#e7c364}audio{width:100%}</style>'
        '<h1>BetterUI vintage alert auditions</h1><p>01–03 per buff are alternatives, not a sequence. '
        'Choose one Triple Threat clip and one Jackpot clip. Start at a comfortable playback volume. '
        'Nothing is registered as an in-game alert yet.</p>' + "".join(cards) + '</html>\n')
    (args.output_dir / "README.txt").write_text(
        'BetterUI original vintage alert auditions\n\n'
        'Open index.html in a browser, or play the OGG/WAV files with an audio player.\n'
        'Choose one triple-threat-* and one jackpot-* variation. These are drafts.\n'
        'Synthesized entirely from mathematical oscillators, seeded noise and envelopes.\n'
        'No recordings, downloaded samples, soundfonts or AI generation services were used.\n'
        f'Generator: tools/{Path(sys.argv[0]).name} in BetterUI.\n'
        'Original sounds and generator are offered under BetterUI\'s Beer-Ware license.\n'
        'levels.json records PCM peaks/RMS and reproducibility hashes, not perceived loudness.\n')
    print(f"Created six deterministic auditions and browser player in {args.output_dir}")


if __name__ == "__main__":
    main()

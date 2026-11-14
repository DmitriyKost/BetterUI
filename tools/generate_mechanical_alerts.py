#!/usr/bin/env python3
"""Layered mechanical alert experiments; no reference audio is read or sampled.

Uses procedural drawer friction, ratchets, damped inharmonic resonances and
small-room reflections instead of the initial tone-led audition approach.
"""
import array
import math
import random

from generate_vintage_alerts import RATE, TAU, add, main

CLIPS = (
    ("triple-threat-01-dry-till", 1.24, "Dry till", "A fast ratchet, moving drawer, solid metal catch and one ringing strike."),
    ("triple-threat-02-heavy-brass", 1.48, "Heavy brass", "A heavier drawer and resonant, slightly beating metal bell."),
    ("triple-threat-03-sharp-catch", 1.28, "Sharp catch", "A crisp mechanism followed by a bright metal strike and latch."),
    ("jackpot-01-register-payout", 1.88, "Register payout", "Drawer and bell followed by a loose scatter of short metal impacts."),
    ("jackpot-02-double-bell-payout", 2.12, "Double bell payout", "Two struck-metal bells over a falling coin-like rattle."),
    ("jackpot-03-heavy-tray", 1.96, "Heavy tray", "A lower mechanism, one bell and a dense short tray rattle."),
)


def strike(samples, rng, start, strength, frequencies, decay, noise_level=0.45):
    # Separate modes/damping and imperfectly aligned excitation produce a
    # metallic impact rather than a harmonic instrument or electronic chord.
    phases = [rng.uniform(-math.pi, math.pi) for _ in frequencies]
    modes = [(freq, 1 / (1 + index * .7), decay * rng.uniform(.65, 1.2), phase)
             for index, (freq, phase) in enumerate(zip(frequencies, phases))]
    last = 0

    def signal(t):
        nonlocal last
        noise = rng.uniform(-1, 1)
        high = noise - last; last = noise
        ring = sum(level * math.sin(TAU * frequency * t + phase) * math.exp(-t / damping)
                   for frequency, level, damping, phase in modes)
        return strength * (ring * .35 + noise_level * high * math.exp(-t / .007))
    add(samples, start, min(1.5, decay * 5), signal)


def drawer(samples, rng, start, seconds, strength):
    low = 0

    def friction(t):
        nonlocal low
        noise = rng.uniform(-1, 1)
        low += .38 * (noise - low)
        envelope = math.sin(math.pi * min(1, t / seconds)) ** .65
        chatter = .5 + .5 * math.sin(TAU * (43 * t + 50 * t * t)) ** 2
        return strength * (noise - low * .8) * envelope * chatter
    add(samples, start, seconds, friction)
    # Irregular tooth spacing and impact strengths; no sampled machinery.
    when = start
    while when < start + seconds * .9:
        strike(samples, rng, when, strength * rng.uniform(.30, .65),
               (390, 810, 2130, 4170), .012, .85)
        when += rng.uniform(.012, .028)


def register_bell(samples, rng, when, strength, pitch=1585, decay=.36):
    # Close paired resonances create natural beating; the high partials have
    # their own decay instead of following a musical harmonic ladder.
    frequencies = (pitch, pitch * 1.006, pitch * 2.84, pitch * 3.53, pitch * 5.08)
    strike(samples, rng, when, strength, frequencies, decay, .8)


def payout(samples, rng, start, seconds, count, strength):
    for index in range(count):
        phase = index / max(1, count - 1)
        when = start + seconds * phase ** .78 + rng.uniform(-.007, .007)
        pitch = rng.uniform(1900, 3150)
        strike(samples, rng, when, strength * rng.uniform(.5, 1) * (1 - phase * .5),
               (pitch, pitch * 1.37, pitch * 2.23), rng.uniform(.012, .035), .75)
        if index % 4 == 0:
            strike(samples, rng, when + .004, strength * .45, (270, 650, 1570), .025)


def synthesize(index, seconds):
    rng = random.Random(832510 + index)
    samples = [0.] * round(RATE * seconds)
    heavy = index in (1, 5)
    drawer(samples, rng, .012, .19 if heavy else .14, .32 if heavy else .27)
    strike(samples, rng, .035, .80, (175, 430, 930, 2280), .022)
    strike(samples, rng, .19 if heavy else .145, .72, (320, 1110, 3250, 6430), .035, .9)
    register_bell(samples, rng, .25 if heavy else .205, .90,
                  (1395 if heavy else 1785 if index == 2 else 1590), .34 if index == 2 else .41)
    strike(samples, rng, .31, .19, (480, 1230, 4530), .017)
    if index >= 3:
        if index == 4:
            register_bell(samples, rng, .43, .62, 1795, .34)
        payout(samples, rng, .39, .98 if index == 4 else .78, 28 if index == 5 else 22, .30)
    # Low-level early room reflections, not copied reference ambience.
    dry = samples[:]
    for milliseconds, gain in ((13, .11), (29, .08), (47, .055), (79, .025)):
        delay = round(RATE * milliseconds / 1000)
        for i in range(delay, len(samples)):
            samples[i] += dry[i - delay] * gain
    previous_input = previous_output = 0
    coefficient = math.exp(-TAU * 100 / RATE)
    for i, value in enumerate(samples):
        filtered = coefficient * (previous_output + value - previous_input)
        previous_input, previous_output = value, filtered
        release = min(1, (len(samples) - i) / (RATE * .035))
        samples[i] = math.tanh(filtered * 1.8) * release
    rms = math.sqrt(sum(value * value for value in samples) / len(samples))
    peak = max(abs(value) for value in samples)
    gain = min(10 ** (-16.5 / 20) / max(rms, 1e-12), .78 / max(peak, 1e-12))
    pcm = array.array('h', (round(value * gain * 32767) for value in samples))
    assert max(abs(value) for value in pcm) < 32767
    return pcm


if __name__ == '__main__':
    main(CLIPS, synthesize)

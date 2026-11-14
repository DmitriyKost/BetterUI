# Roll the Bones cash-register alert

Source: **Cash Register Fake.wav**, CapsLok, 2013-04-10.

- Source page: https://freesound.org/people/CapsLok/sounds/184438/
- License: **CC0 1.0**, https://creativecommons.org/publicdomain/zero/1.0/
- Public preview used: https://cdn.freesound.org/previews/184/184438_850742-hq.mp3
- Edit: first **1.2 seconds**, with a **10 ms fade-out** at 1.19 seconds.
- Mastering: transient compression (threshold 0.03, ratio 3:1, attack 2 ms,
  release 70 ms), 10x gain, peak limiter at 0.84 (-1.5 dBFS), then volume scaling.
- Encoding: stereo, 44.1 kHz OGG Vorbis, quality 6.

`rtb-cash-register-10.ogg` through `rtb-cash-register-100.ogg` contain
pre-scaled amplitudes. This permits per-alert volume without changing global
audio CVars; `AddAuraSound` has no individual-volume field. Zero volume mutes
by unregistering the alert. Volume 100 uses the boosted/compressed master.
Decoded 100% OGG mean volume is approximately -17.1 dBFS (previously -28.4),
with a -1.5 dBFS sample peak. These are file measurements, not in-game loudness.
Native Master-channel volume/mute still applies.

Reproduce the approved base edit with ffmpeg:

```sh
ffmpeg -i 'https://cdn.freesound.org/previews/184/184438_850742-hq.mp3' \
  -t 1.2 -af 'afade=t=out:st=1.19:d=0.01' -map_metadata -1 \
  -ar 44100 -c:a pcm_s24le /tmp/opencode/rtb-quiet-original.wav
python3 tools/prepare_rtb_sound.py --input /tmp/opencode/rtb-quiet-original.wav --output-dir Sounds --overwrite
```

Use the quiet source edit as input, not an already boosted output. The preparation
tool refuses to overwrite existing encodes unless `--overwrite` is given. The CC0 recording
is not part of the original synthesized auditions and is not claimed as original
BetterUI audio.

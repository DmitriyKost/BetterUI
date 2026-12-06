# Asset provenance

## Roll the Bones cash-register sound

`Sounds/rtb-cash-register-*.ogg` are volume-scaled edits of CapsLok's
**Cash Register Fake.wav**, Freesound sound 184438, published under **CC0 1.0**.
They use the selected first 1.2 seconds, not any Pixabay recording. See
[Sounds/README.md](Sounds/README.md) for source, license and exact edit/build
commands. The third-party recording retains its CC0 status.

## Bar fill textures

`Smooth.tga` is original BetterUI artwork, generated entirely by
`tools/generate_smooth_texture.py`. It uses a mathematical vertical grayscale
gradient with a broad upper highlight, darker lower edge, and full opacity.
`Soft.tga` and `Dim.tga` are original variants from the same generator. Soft
uses a lower-contrast gradient; Dim uses a darker, low-contrast gradient.
All three textures and the generator use BetterUI's Beer-Ware license.
`Core/SharedMedia.lua` registers the original `Smooth.tga` as **BetterUI Smooth**
with LibSharedMedia-3.0 when that library is available, including a library
loaded later by another addon. No other addon's texture selection is changed.

Regenerate or verify from the repository root:

```sh
python3 tools/generate_smooth_texture.py --variant all
python3 tools/generate_smooth_texture.py --variant all --check
```

Each image is an uncompressed 256×32, 32-bit TGA with a top-left origin.
Each row is horizontally uniform so small shield/resource fills do not gain
transparent end padding or baked end-cap shading. Runtime color comes from
the status bar tint.

## Vintage alert auditions

`tools/generate_vintage_alerts.py` synthesizes original cash-register and
mechanical-payout-style sounds from oscillators, seeded noise, decaying metallic
modes, and mechanical transients. No recordings or third-party sound samples
are used. The generator and its original audio use BetterUI's Beer-Ware license.

Create six draft variations in a new directory (Python 3 and ffmpeg required):

```sh
python3 tools/generate_vintage_alerts.py --output-dir /tmp/opencode/BetterUI-vintage-auditions
```

Use `--wav-only` to omit ffmpeg encoding. Outputs include 44.1 kHz mono PCM WAV,
OGG Vorbis previews, a local HTML audition player, and a PCM level/hash report.
The script verifies repeated synthesis produces identical PCM. OGG container
metadata may vary between encodes. Draft audio is generated outside the addon;
no aura sounds are registered or draft clips shipped in the runtime manifest.

`tools/generate_mechanical_alerts.py` provides a second, more layered synthesis
experiment using the same audition writer. It adds procedural drawer friction,
ratchets, inharmonic struck-metal resonances and early room reflections. Its
signal generator does not load, decode or sample reference recordings. Generate
this version with:

```sh
python3 tools/generate_mechanical_alerts.py --output-dir /tmp/opencode/BetterUI-mechanical-auditions
```

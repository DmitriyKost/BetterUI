# Asset provenance

## Smooth.tga

`Smooth.tga` is original BetterUI artwork, generated entirely by
`tools/generate_smooth_texture.py`. It uses a mathematical vertical grayscale
gradient with a broad upper highlight, darker lower edge, and full opacity.

Regenerate or verify from the repository root:

```sh
python3 tools/generate_smooth_texture.py
python3 tools/generate_smooth_texture.py --check
```

The image is an uncompressed 256×32, 32-bit TGA with a top-left origin.
Each row is horizontally uniform so small shield/resource fills do not gain
transparent end padding or baked end-cap shading. Runtime color comes from
the status bar tint.

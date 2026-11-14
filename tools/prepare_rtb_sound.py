#!/usr/bin/env python3
"""Compress/boost the approved quiet 1.2s CC0 edit, then encode ten volume steps."""
import argparse
from pathlib import Path
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--input', required=True, type=Path, help='Approved 1.2-second edit, not an unrelated recording')
parser.add_argument('--output-dir', required=True, type=Path)
parser.add_argument('--overwrite', action='store_true', help='Replace previously generated variants')
args = parser.parse_args()
if not args.input.is_file() or not args.output_dir.parent.is_dir():
    parser.error('Input file and output parent must exist')
args.output_dir.mkdir(exist_ok=True)
for level in range(10, 101, 10):
    destination = args.output_dir / f'rtb-cash-register-{level}.ogg'
    # Reduce the clip's sharp transient-to-body difference before adding gain.
    # Limit the full-level master FIRST, so the slider remains a linear scale
    # of one consistent sound rather than changing compression at each step.
    filters = ('acompressor=threshold=0.03:ratio=3:attack=2:release=70:makeup=1,'
               'volume=10,alimiter=limit=0.84:level=false:latency=true,'
               f'volume={level / 100}')
    subprocess.run(['ffmpeg', '-v', 'error', '-nostdin', '-y' if args.overwrite else '-n', '-i', str(args.input),
                    '-af', filters, '-map_metadata', '-1', '-ar', '44100',
                    '-c:a', 'libvorbis', '-q:a', '6', str(destination)], check=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-nostdin', '-i', str(destination), '-f', 'null', '-'], check=True)
    print(destination)

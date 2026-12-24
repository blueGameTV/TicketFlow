#!/usr/bin/env python3
"""Render QR SVG entirely locally; intentionally no network requests."""
import io
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'vendor' / 'qr_python'))
import qrcode
from qrcode.image.svg import SvgPathImage

if len(sys.argv) != 2 or not sys.argv[1].startswith('otpauth://totp/'):
    raise SystemExit(2)
qr = qrcode.QRCode(error_correction=qrcode.constants.ERROR_CORRECT_M, border=2)
qr.add_data(sys.argv[1])
qr.make(fit=True)
img = qr.make_image(image_factory=SvgPathImage)
out = io.BytesIO()
img.save(out)
sys.stdout.buffer.write(out.getvalue())

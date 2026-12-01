import sys
from pathlib import Path

import numpy as np
from PIL import Image

KOK = Path(__file__).resolve().parents[1]
FIG = KOK / "Figures" / "Rev1"
CIKTI = KOK / "Results" / "Rev1" / "denetim" / "figur_gorsel"
CIKTI.mkdir(parents=True, exist_ok=True)

MACHADO = {
    "deuteranopi": np.array([[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]]),
    "protanopi": np.array([[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]]),
    "tritanopi": np.array([[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]]),
}


def dogrusal(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.round(255 * np.where(c <= 0.0031308, 12.92 * c, 1.055 * c ** (1 / 2.4) - 0.055)).astype(np.uint8)


def main():
    for png in sorted(FIG.rglob("*.png")):
        rgb = np.asarray(Image.open(png).convert("RGB")).astype(float)
        lin = dogrusal(rgb)
        gri = 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]
        Image.fromarray(srgb(np.repeat(gri[..., None], 3, axis=2))).save(CIKTI / f"{png.stem}_gri.png", pnginfo=None)
        for ad, m in MACHADO.items():
            Image.fromarray(srgb(lin @ m.T)).save(CIKTI / f"{png.stem}_{ad}.png")
        print(png.name, "→ gri, deuteranopi, protanopi, tritanopi")


if __name__ == "__main__":
    sys.exit(main())

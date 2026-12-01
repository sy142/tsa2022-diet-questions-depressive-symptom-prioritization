import json
import math
import re
import sys
from datetime import datetime, timedelta
from pathlib import Path

KOK = Path(__file__).resolve().parents[1]
LOG = KOK / "Results" / "Rev1" / "log" / "analiz_rev1_log.txt"
KILIT = KOK / "R_Data ve Python Data" / "rev1" / "ra" / "B_kilidi.json"
HEDEF = datetime.fromisoformat(sys.argv[1]) if len(sys.argv) > 1 else None
KAPI_DK = 3.0
ISCI = 3
PILOT = 3

if KILIT.exists():
    sys.exit(f"B zaten sabitlendi: {KILIT.read_text(encoding='utf-8')}")
satir = [s for s in LOG.read_text(encoding="utf-8").splitlines() if "RA pilot bitti" in s][-1]
dakika = float(re.search(r"ortalama ([0-9.]+) dk duvar", satir).group(1))
verim = 60 * ISCI / dakika
simdi = datetime.now()
baslangic = simdi + timedelta(minutes=KAPI_DK)
hedef = HEDEF or simdi.replace(hour=8, minute=0, second=0, microsecond=0)
kalan_saat = (hedef - baslangic).total_seconds() / 3600
B_tahmin = PILOT + math.floor(verim * kalan_saat)
B = min(300, max(100, B_tahmin))
tur = math.ceil((B - PILOT) / ISCI)
bitis = baslangic + timedelta(minutes=tur * dakika)
kilit = {
    "B": B,
    "zaman": simdi.strftime("%Y-%m-%d %H:%M:%S"),
    "kural": "B = 3 (pilot) + floor(throughput × hours from the main-run start to 08:00), bounded to 100–300; if below 100, B = 100 with the estimated end time; fixed before any replicate difference was viewed",
    "pilot_duvar_dk": round(dakika, 2),
    "verim_tekrar_saat": round(verim, 2),
    "ana_kosu_baslangic_tahmini": baslangic.strftime("%Y-%m-%d %H:%M"),
    "B_tahmini_08": B_tahmin,
    "bitis_tahmini": bitis.strftime("%Y-%m-%d %H:%M"),
    "pilot_satiri": satir,
}
KILIT.write_text(json.dumps(kilit, ensure_ascii=False, indent=2), encoding="utf-8", newline="\n")
print(json.dumps(kilit, ensure_ascii=True, indent=2))

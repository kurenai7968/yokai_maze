#!/usr/bin/env python3
"""
Subset official SIL OFL 1.1 Wafū fonts for Yokai Maze TD (en / zh_TW / zh_CN / ja / ko).
Scans data/l10n/*.json, data/*.json, and scripts/**/*.gd so every UI character
across all 5 locales is guaranteed present while keeping bundle size minimal.
"""

from pathlib import Path
import sys
from fontTools.subset import Options, Subsetter, load_font, save_font


ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("/tmp/yokai_raw_fonts")
OUT_DIR = ROOT / "assets" / "fonts"

EXTRA_CHARS = (
    "".join(chr(c) for c in range(0x20, 0x7F))
    + "×÷±·・—–…「」『』【】（）〔〕《》、。，．：；！？％＋－＝～"
    + "◆◇●○★☆♥✓▲▼▶◀←→↑↓｜"
    + "狐雪雷鴉木河九天貓冰神麒龍照入結極完破"
    + "繁體中文简体日本語한국어English"
)


def collect_project_chars() -> set[str]:
    chars = set(EXTRA_CHARS)
    scan_paths = [
        *sorted((ROOT / "data" / "l10n").glob("*.json")),
        *sorted((ROOT / "data").glob("*.json")),
        *sorted((ROOT / "scripts").rglob("*.gd")),
    ]
    for path in scan_paths:
        text = path.read_text(encoding="utf-8")
        chars.update(text)
    return {ch for ch in chars if ord(ch) >= 0x20}


def subset_font(src_path: Path, out_path: Path, chars: set[str]) -> tuple[int, int]:
    font = load_font(str(src_path), Options())
    cmap = font.getBestCmap() or {}
    supported_unicodes = [ord(ch) for ch in chars if ord(ch) in cmap]
    options = Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.hinting = True
    options.desubroutinize = True
    subsetter = Subsetter(options=options)
    subsetter.populate(unicodes=supported_unicodes)
    subsetter.subset(font)
    save_font(font, str(out_path), options)
    return len(supported_unicodes), out_path.stat().st_size


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    all_chars = collect_project_chars()
    print(f"Collected {len(all_chars)} unique characters across 5 locales + scripts.")

    jobs = [
        ("LXGWWenKaiTC-Regular.ttf", "LXGWWenKaiTC-Subset.ttf"),
        ("GowunBatang-Regular.ttf", "GowunBatang-Subset.ttf"),
        ("YujiSyuku-Regular.ttf", "YujiSyuku-Subset.ttf"),
    ]
    for src_name, out_name in jobs:
        src = SRC_DIR / src_name
        if not src.exists():
            raise FileNotFoundError(f"Missing raw font: {src}")
        out = OUT_DIR / out_name
        count, size_bytes = subset_font(src, out, all_chars)
        print(f"  {out_name}: {count} glyphs, {size_bytes / 1024:.1f} KB")


if __name__ == "__main__":
    main()

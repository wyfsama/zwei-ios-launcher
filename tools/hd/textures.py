# SPDX-License-Identifier: GPL-2.0-or-later
"""Local, opt-in PPSSPP texture curation. No network or game acquisition."""
import argparse
import configparser
import hashlib
import json
import re
import shutil
import tempfile
import zipfile
from pathlib import Path
from PIL import Image

NAME = re.compile(r"([0-9a-f]{24})(?:_([0-9]+))?\.png")
GAME_ID = "ULJM05392"
CATEGORIES = {"unclassified", "character", "map", "item", "font", "ui", "effect", "other"}
MODES = {"skip", "nearest", "lanczos", "custom"}
MAX_PIXELS = 4096 * 4096
MAX_SOURCE_PIXELS = 512 * 512


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inspect_png(path):
    if path.is_symlink() or not path.is_file():
        raise ValueError(f"Not a regular texture: {path}")
    with Image.open(path) as image:
        if image.format != "PNG" or image.width * image.height > MAX_SOURCE_PIXELS:
            raise ValueError(f"Unexpected texture format or dimensions: {path.name}")
        if getattr(image, "n_frames", 1) != 1:
            raise ValueError(f"Animated PNG is not supported: {path.name}")
        image.load()
        alpha = image.convert("RGBA").getchannel("A")
        lo, hi = alpha.getextrema()
        return [image.width, image.height], "opaque" if lo == hi == 255 else "transparent"


def ini(config):
    if config.is_symlink() or not config.is_file():
        raise ValueError("Use the textures.ini produced by PPSSPP before capturing textures.")
    parser = configparser.ConfigParser(interpolation=None, strict=True)
    parser.read_string(config.read_text(encoding="utf-8-sig"))
    if parser.get("options", "hash", fallback="").strip('"').lower() not in {"xxh64", "xxh32"}:
        raise ValueError("Choose a strong PPSSPP hash before capture (xxh64 preferred).")
    # An existing pack with overrides may route a hash away from the default filename.
    if parser.has_section("hashes") and list(parser["hashes"]):
        raise ValueError("Start with an unmodified dump configuration without hash aliases.")
    return digest(config)


def scan(source, manifest):
    source = Path(source)
    manifest = Path(manifest)
    config_hash = ini(source / "textures.ini")
    dump = source / "new"
    if not dump.is_dir() or dump.is_symlink():
        raise ValueError("Expected PPSSPP TEXTURES/ULJM05392/new directory")
    entries = []
    ignored = []
    for path in sorted(dump.iterdir()):
        match = NAME.fullmatch(path.name)
        if not match or path.is_symlink():
            ignored.append(path.name)
            continue
        size, alpha = inspect_png(path)
        entries.append({"file": path.name, "sha256": digest(path), "size": size,
                        "alpha": alpha, "category": "unclassified", "mode": "skip", "scale": 2})
    if not entries:
        raise ValueError("No compatible PNG dumps found. Confirm the game and hash settings.")
    data = {"schema": 1, "game_id": GAME_ID, "config_sha256": config_hash,
            "entries": entries, "ignored": ignored}
    with manifest.open("x", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    return len(entries)


def approved(source, manifest):
    data = json.loads(Path(manifest).read_text(encoding="utf-8"))
    if data.get("schema") != 1 or data.get("game_id") != GAME_ID:
        raise ValueError("Wrong manifest version or game ID")
    if data["config_sha256"] != ini(source / "textures.ini"):
        raise ValueError("Original texture configuration changed after capture")
    entries = {}
    groups = {}
    for record in data["entries"]:
        name = record["file"]
        match = NAME.fullmatch(name)
        if not match or name in entries:
            raise ValueError(f"Invalid or duplicate filename: {name}")
        mode, scale, category = record["mode"], record["scale"], record["category"]
        if mode not in MODES or type(scale) is not int or scale not in (2, 3, 4) or category not in CATEGORIES:
            raise ValueError(f"Invalid plan: {name}")
        entries[name] = record
        if mode != "skip":
            if category == "unclassified":
                raise ValueError(f"Classify the texture before enabling: {name}")
            path = source / "new" / name
            size, alpha = inspect_png(path)
            if size != record["size"] or alpha != record["alpha"] or digest(path) != record["sha256"]:
                raise ValueError(f"Input changed after review: {name}")
            w, h = size
            if w * h * scale**2 > MAX_PIXELS:
                raise ValueError(f"Replacement too large: {name}")
            if mode == "custom":
                custom = source / "reviewed" / name
                if custom.is_symlink() or not custom.is_file():
                    raise ValueError(f"Missing manually reviewed artwork: {name}")
                if record.get("reviewed_sha256") != digest(custom):
                    raise ValueError(f"Review the SHA256 of the edited artwork: {name}")
                with Image.open(custom) as im:
                    if im.format != "PNG" or im.size != (w*scale,h*scale) or getattr(im,"n_frames",1)!=1:
                        raise ValueError(f"Manually reviewed artwork must preserve scaled dimensions: {name}")
                    im.load()
                    if alpha == "transparent" and im.convert("RGBA").getchannel("A").getextrema()[0]==255:
                        raise ValueError(f"Edited artwork lost transparency: {name}")
            group = match.group(1)
            level = int(match.group(2) or 0)
            if level in groups.setdefault(group, {}):
                raise ValueError(f"Duplicate mip level: {name}")
            groups[group][level] = (w, h, scale, mode)
    for group, levels in groups.items():
        if 0 not in levels:
            raise ValueError(f"Missing selected base mip for {group}")
        w, h, scale, mode = levels[0]
        for level, (lw, lh, ls, lm) in levels.items():
            if ls != scale or lm != mode or (lw, lh) != (max(1, w >> level), max(1, h >> level)):
                raise ValueError(f"Inconsistent mip replacements for {group}")
    selected = [e for e in entries.values() if e["mode"] != "skip"]
    if not selected:
        raise ValueError("No textures approved. Review the manifest and select a small test group.")
    return selected


def build(source, manifest, output, limit_mib=128):
    source = Path(source).resolve()
    output = Path(output).resolve()
    if output.exists() or output.is_relative_to(source) or source.is_relative_to(output):
        raise ValueError("Choose a new output directory outside the original capture folder")
    selected = approved(source, manifest)
    estimated = sum(e["size"][0]*e["size"][1]*e["scale"]**2*4 for e in selected)
    if estimated > limit_mib * 1024**2:
        raise ValueError(f"RGBA memory estimate {estimated/1024**2:.1f} MiB exceeds budget")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent, prefix=".zwei-hd-") as temp:
        stage = Path(temp) / "pack"
        stage.mkdir()
        shutil.copyfile(source / "textures.ini", stage / "textures.ini")
        report = []
        for entry in selected:
            name = entry["file"]
            w, h = entry["size"]
            scale = entry["scale"]
            filter_ = Image.Resampling.NEAREST if entry["mode"] == "nearest" else Image.Resampling.LANCZOS
            with Image.open(source / ("reviewed" if entry["mode"]=="custom" else "new") / name) as original:
                # Pillow resizes RGBA with premultiplied alpha internally for filtered modes.
                result = original.convert("RGBA")
                if entry["mode"]!="custom":
                    result=result.resize((w*scale,h*scale),filter_)
                result.save(stage / name, format="PNG")
            with Image.open(stage / name) as check:
                if check.size != (w*scale,h*scale) or check.mode != "RGBA":
                    raise ValueError(f"Output validation failed: {name}")
                check.verify()
            report.append({"file": name, "category": entry["category"],
                           "size": [w*scale,h*scale], "sha256": digest(stage/name)})
        (stage / "local-report.json").write_text(json.dumps({
            "schema": 1, "game_id": GAME_ID, "count": len(report),
            "estimated_uncompressed_rgba_bytes": estimated, "textures": report,
            "visual_review_required": True
        }, indent=2), encoding="utf-8")
        if output.exists():
            raise ValueError("Output appeared during build; not overwriting")
        stage.rename(output)
    return len(selected), estimated


def package(pack, target):
    pack, target = Path(pack), Path(target)
    ini(pack / "textures.ini")
    report = json.loads((pack / "local-report.json").read_text(encoding="utf-8"))
    if report.get("game_id") != GAME_ID or not report.get("textures"):
        raise ValueError("Missing approved local pack report")
    names = set()
    for item in report["textures"]:
        name = item["file"]
        if not NAME.fullmatch(name) or name in names:
            raise ValueError("Invalid local pack report")
        path = pack / name
        if path.is_symlink() or digest(path) != item["sha256"]:
            raise ValueError("Pack changed since build")
        names.add(name)
    with zipfile.ZipFile(target, "x", compression=zipfile.ZIP_STORED) as archive:
        archive.write(pack / "textures.ini", "textures.ini")
        for name in sorted(names):
            archive.write(pack / name, name)
    return len(names)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    for command in ("scan", "build"):
        p = sub.add_parser(command)
        p.add_argument("source", type=Path, help="PPSSPP game texture directory containing textures.ini and new/")
        p.add_argument("manifest", type=Path)
        if command == "build":
            p.add_argument("output", type=Path)
            p.add_argument("--limit-mib", type=int, choices=range(1, 513), default=128)
    p = sub.add_parser("package")
    p.add_argument("pack", type=Path)
    p.add_argument("target", type=Path)
    args = parser.parse_args()
    try:
        if args.command == "scan":
            print(f"Scanned {scan(args.source,args.manifest)} textures; all initially disabled.")
        elif args.command == "build":
            count, ram = build(args.source,args.manifest,args.output,args.limit_mib)
            print(f"Created {count} reviewed textures; RGBA estimate {ram/1024**2:.2f} MiB.")
        else:
            print(f"Created local PPSSPP pack with {package(args.pack,args.target)} textures.")
    except (ValueError, OSError, KeyError, TypeError, configparser.Error) as error:
        parser.exit(1, f"Error: {error}\n")


if __name__ == "__main__":
    main()

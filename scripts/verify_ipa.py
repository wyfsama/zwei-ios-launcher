"""Verify packaging only; this does not prove installation or runtime."""
from pathlib import PurePosixPath
from zipfile import ZipFile
import plistlib, sys
with ZipFile(sys.argv[1]) as z:
    names = z.namelist()
    assert z.testzip() is None
    plists = [n for n in names if n.count("/") == 2 and n.startswith("Payload/") and n.endswith(".app/Info.plist")]
    assert len(plists) == 1, plists
    prefix = plists[0].removesuffix("Info.plist")
    p = plistlib.loads(z.read(plists[0]))
    assert p["CFBundleIdentifier"] == "org.personal.zwei.psp"
    assert p["CFBundleDisplayName"] == "Zwei Offline"
    assert prefix + p["CFBundleExecutable"] in names
    assert prefix + "PPSSPP-LICENSE.txt" in names
    assert not any(PurePosixPath(n).suffix.lower() in {".iso", ".cso", ".chd", ".pbp"} for n in names)
    print("IPA packaging checks passed (unsigned; device test required).")

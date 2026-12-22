"""Apply the personal-game launcher changes to PPSSPP v2.0.1, GPL-2.0-or-later."""
from pathlib import Path
import sys
import subprocess

UPSTREAM = "267700baf996270cbc17dc8df31d6f817f6a25b2"
def replace_once(text, before, after):
    if text.count(before) != 1:
        raise ValueError(f"Expected exactly one upstream anchor: {before!r}")
    return text.replace(before, after, 1)
def patch(root):
    root = Path(root)
    if subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip() != UPSTREAM:
        raise ValueError("Unsupported PPSSPP revision")
    scene = root / "ios/SceneDelegate.mm"
    cmake = root / "CMakeLists.txt"
    conf = root / "Core/Config.cpp"
    scene_text = replace_once(scene.read_text(), '\tif (startupPath.length > 0) {\n\t\t// Keep cold-start argv behavior aligned with processFilePath().',
        '''\t// Local single-game launcher modification, 2026-12-22.
\t// Files supplied by the user stay in Documents, never in the app bundle.
\t// Do not override an explicit external file or internal restart command.
\tif (startupPath.length == 0 && extraArgs.empty() && self.window == nil) {
\t\tNSString *docs = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES) firstObject];
\t\tfor (NSString *name in @[@"Zwei.iso", @"Zwei.cso"]) {
\t\t\tNSString *candidate = [docs stringByAppendingPathComponent:name];
\t\t\tBOOL isDir = NO;
\t\t\tif ([[NSFileManager defaultManager] fileExistsAtPath:candidate isDirectory:&isDir] &&
\t\t\t    !isDir && [[NSFileManager defaultManager] isReadableFileAtPath:candidate]) {
\t\t\t\tstartupPath = candidate;
\t\t\t\tbreak;
\t\t\t}
\t\t}
\t}
\tif (startupPath.length > 0) {
\t\t// Keep cold-start argv behavior aligned with processFilePath().''')
    cmake_text = replace_once(cmake.read_text(), '\t# Copies the assets into the bundle, and injects the version into the plist.',
        '''\t# Local single-game launcher modification, 2026-12-22.
\tif(IOS AND NOT TVOS)
\t\tset(BUNDLE_IDENTIFIER "org.personal.zwei.psp")
\t\tset(DISPLAY_NAME "Zwei Offline")
\tendif()
\t# Copies the assets into the bundle, and injects the version into the plist.''')
    config_text = replace_once(conf.read_text(), 'ConfigSetting("AutoLoadSaveState", SETTING(g_Config, iAutoLoadSaveState), 0, CfgFlag::PER_GAME)',
        'ConfigSetting("AutoLoadSaveState", SETTING(g_Config, iAutoLoadSaveState), 2, CfgFlag::PER_GAME) // Local launcher: newest existing save, 2026-12-22.')
    for file, text in [(scene, scene_text), (cmake, cmake_text), (conf, config_text)]:
        file.write_text(text)
if __name__ == "__main__":
    patch(sys.argv[1])

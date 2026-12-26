"""Apply the personal-game launcher changes to PPSSPP v2.0.1, GPL-2.0-or-later."""
from pathlib import Path
import sys
import subprocess
import shutil
import plistlib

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
    # Local iOS home screen artwork, 2026-12-23.
    cmake_text = replace_once(cmake_text, 'set(ICON_NAME "AppIcon")', 'set(ICON_NAME "ZweiIcon")')
    catalog = Path(__file__).with_name("ZweiIcon.appiconset")
    shutil.copytree(catalog, root / "ios/assets.xcassets" / catalog.name)
    shutil.copytree(Path(__file__).with_name("ZweiHUD"), root / "ios/assets.xcassets", dirs_exist_ok=True)
    prototype = Path(__file__).resolve().parents[1] / "prototype"
    touch = root / "ios/ZweiTouch"
    shutil.copytree(prototype / "ios", touch / "ios")
    shutil.copy2(prototype / "TouchModel.hpp", touch)
    screenshot = root / "Core/Screenshot.cpp"
    hook = "bool ScreenshotNotifyPostGameRender(Draw::DrawContext *draw) {"
    screenshot.write_text(replace_once(screenshot.read_text(), hook,
        '#if PPSSPP_PLATFORM(IOS) && !PPSSPP_PLATFORM(TVOS)\n'
        '#include "ios/ZweiTouch/ios/InventoryRender.inc"\n#endif\n' + hook +
        '\n#if PPSSPP_PLATFORM(IOS) && !PPSSPP_PLATFORM(TVOS)\n'
        '    if (g_pendingScreenshot.path.empty() && ZweiProcessInventory()) return true;\n#endif'))
    overlay = "ios/ZweiTouch/ios/ZTouchOverlay.mm"
    cmake_text = replace_once(cmake_text, "\t\t\tios/CameraHelper.h",
        f"\t\t\t{overlay}\n\t\t\tios/CameraHelper.h")
    cmake_text = replace_once(cmake_text, "set_source_files_properties(ios/AppDelegate.mm",
        f"set_source_files_properties({overlay}\n\t\tios/AppDelegate.mm")
    controller = root / "ios/ViewController.mm"
    controller_text = controller.read_text()
    for anchor, addition in [
        ('#import "ios/CameraHelper.h"', '\n#import "ZweiTouch/ios/ZTouchOverlay.h"\n#include "Core/HLE/sceCtrl.h"\n#include "Core/ELF/ParamSFO.h"'),
        ("@implementation PPSSPPViewController {", "\n#if !PPSSPP_PLATFORM(TVOS)\n ZTouchOverlay *zweiTouch_;\n UIButton *zweiPause_;\n#endif"),
        ("self.view.multipleTouchEnabled = YES;", "\n\t[self setupZweiTouch];"),
        ("- (void)updateGesture {", "\n\t[self refreshZweiTouch];"),
        ("- (void)willResignActive {", "\n#if !PPSSPP_PLATFORM(TVOS)\n\t[zweiTouch_ cancelAllInputs];\n#endif"),
    ]:
        controller_text = replace_once(controller_text, anchor, anchor + addition)
    controller_text = replace_once(controller_text, "- (void)updateGesture {",
        '#include "ZweiTouch/ios/ZweiController.inc"\n\n- (void)updateGesture {')
    controller.write_text(controller_text)
    # Launcher presentation on iPhone, 2026-12-23. Apply even with imported settings.
    plist = root / "ios/PPSSPP-Info.plist"
    info = plistlib.loads(plist.read_bytes())
    info["UISupportedInterfaceOrientations"] = [
        "UIInterfaceOrientationLandscapeLeft", "UIInterfaceOrientationLandscapeRight"]
    plist.write_bytes(plistlib.dumps(info, sort_keys=False))
    delegate = root / "ios/AppDelegate.mm"
    signature = "supportedInterfaceOrientationsForWindow:(UIWindow *)window {"
    delegate.write_text(replace_once(delegate.read_text(), signature,
        signature + "\n\tif (!IS_IPAD()) return UIInterfaceOrientationMaskLandscape;"))
    screen = root / "UI/EmuScreen.cpp"
    pad = "root_ = CreatePadLayout(touch, bounds.w, bounds.h, &pauseTrigger_, &g_controlMapper);"
    screen.write_text(replace_once(screen.read_text(), pad,
        '#if PPSSPP_PLATFORM(IOS) && !PPSSPP_PLATFORM(TVOS)\n'
        '\tif (g_paramSFO.GetValueString("DISC_ID") == "ULJM05392") {\n'
        '\t\troot_ = new UI::AnchorLayout(new UI::LayoutParams(UI::FILL_PARENT, UI::FILL_PARENT));\n'
        '\t} else\n#endif\n\t{\n\t\t' + pad + '\n\t}'))
    config_text = replace_once(conf.read_text(), 'ConfigSetting("AutoLoadSaveState", SETTING(g_Config, iAutoLoadSaveState), 0, CfgFlag::PER_GAME)',
        'ConfigSetting("AutoLoadSaveState", SETTING(g_Config, iAutoLoadSaveState), 2, CfgFlag::PER_GAME) // Local launcher: newest existing save, 2026-12-22.')
    for file, text in [(scene, scene_text), (cmake, cmake_text), (conf, config_text)]:
        file.write_text(text)
if __name__ == "__main__":
    patch(sys.argv[1])

# AGENTS.md — 双星物语 1 iOS 适配

## 目标与约束（所有 Agent / Cursor 接手时必读）

- 目标设备：未越狱 iPhone 14 Pro；独立安装 IPA、本地离线运行，不依赖外部 PPSSPP App、远程串流、越狱或 JIT 解锁。
- 用户已接受 PPSSPP 作为内嵌 PSP **运行核心**。目标是 D2R Mobile 式专用移动交互体验，而不是模拟器换名字或换皮。不得称为 Falcom 官方移植或已经实现原生游戏引擎。
- 优先使用当前公开 GitHub 仓库的免费标准 macOS GitHub Actions；备用才是用户自己的 Mac + Cursor。不使用大型收费 runner、付费云 Mac、付费开发者账号或购买其他软件，除非用户明确批准费用。
- 游戏程序、ISO/CSO/PBP、版权素材、汉化补丁须由用户合法取得/获得相应授权，**不得下载未经授权的镜像、绕过 DRM、上传游戏文件或签名凭据到仓库**。保护用户的本地存档与 Apple ID。保留 PPSSPP 上游 GPL 及完整对应源代码、修改日期和许可声明。
- 每一步区分源码检查、宿主机测试、iPhone SDK 编译、IPA 打包、真实签名安装、真机运行。不能用前一项替代后一项。遇到可逆代码/构建错误主动解决；只有没法继续、需用户设备、账户确认或额外费用时找用户。
- 不要在没有证据时写“已完美运行”“原生移植”“60 FPS”“自动存档已实现”。对游戏兼容、菜单语义、画面、声音、性能注明未验证。

## 当前项目结构与进度

- 上游 PPSSPP `v2.0.1`，固定 commit `267700baf996270cbc17dc8df31d6f817f6a25b2`；`scripts/apply.py` 在精确上游源代码中施加小范围补丁，`upstream-changes.patch` 是初次可审查补丁记录。
- `scripts/build.sh`：递归拉取上游/子模块，CMake Xcode 工程，设置 `IOS_APP_STORE=ON`（无 JIT），构建 arm64 iPhone unsigned IPA，校验 Info.plist / 设备架构；提供对应完整源代码压缩包及 SHA256。
- `scripts/verify_ipa.py` 与 `tests/test_packaging.py`：包结构、独立标识、禁止镜像等测试。
- `prototype/TouchModel.hpp`、`prototype/test_touch.cpp`：与运行核心解耦的 C++17 触控状态机，已实际宿主机编译通过；多指并发、手指归属、取消、死区、物理安全区布局和菜单模式释放。
- `prototype/ios/ZTouchOverlay.h/.mm`：UIKit 原生触控覆盖层，摇杆和攻击/技能/切换/菜单按钮、转场和失焦清空输入、回调输出。尚未接入 PSP 模拟核心；不能把触控层 SDK 编译当成游戏操作实测。
- `docs/architecture-feasibility.md`：原生、Windows 兼容、PSP 及 D2R Mobile 设计比较和验收关卡。未找到可合法使用的完整 Zwei 开源引擎；Windows 路线保留，D2R Mobile 的 Switch ARM64 离线处理方案无法直接搬到 MIPS/Windows x86。
- 目前未获得正版游戏文件，未完成正式签名/真机测试，也未实现自动写即时存档。初版 launcher 能尝试在冷启动时自动读取 Documents/Zwei.iso 或 Zwei.cso；缺文件时进入模拟器界面。缺实际测试是明确阻塞，不得伪造结果。

## 首选：免费 GitHub Actions

1. 查看 [Actions](https://github.com/wyfsama/zwei-ios-launcher/actions)，查最新实际运行、commit、job 步骤与日志，不重复触发已有排队/运行中的任务。
2. `.github/workflows/ios.yml` 负责未签名 IPA；`.github/workflows/prototype-check.yml` 负责 C++ 测试与 arm64 iPhone SDK 编译 UIKit 对象。
3. 初始 macos-latest ARM64 两个任务因 Runner 没有分配而失败，非 C++/Objective-C++ 编译错误。已切换 GitHub 免费标准 `macos-26-intel` 交叉编译 arm64。近期运行：[IPA #2](https://github.com/wyfsama/zwei-ios-launcher/actions/runs/51063088239) 已完成源码编译，但归档链接失败：CMake 的 lib/Release 与 Xcode Archive 的 UninstalledProducts/iphoneos 不一致。已改为常规 Release device build 后直接打包 .app。21:47 [IPA #3](https://github.com/wyfsama/zwei-ios-launcher/actions/runs/51069227331) 成功，arm64、包标识和打包检查通过，三份文件上传成功。[未签名 IPA 与对应源码](https://github.com/wyfsama/zwei-ios-launcher/actions/runs/51069227331/artifacts/17552774955) 保留至 12 月 29 日；尚未真机签名或验证游戏。[触控 SDK #3](https://github.com/wyfsama/zwei-ios-launcher/actions/runs/51064950476) 已通过。
4. 队列容量问题与编译代码错误要分开处理；重复容量失败不要无限重试或开启收费资源。拥有者要求公有免费 runner，工作流拒绝在私仓运行。每个修复须最小化、验证并记录依据。
5. 构建成功后确认 `dist/Zwei-Offline-unsigned.ipa`、`dist/PPSSPP-Zwei-corresponding-source.tar.xz`、`dist/SHA256SUMS`。下载并运行包验证与校验和检查；未签名 IPA 不等于可直接在 iPhone 打开。

## 备用：用户自己的 Mac + Cursor

只有云端免费 runner 不能正常提供编译时才切换。用户在 Mac 安装免费的 Xcode（完整 App，不只有 CLT），确认同意相关许可及 SDK，Git、CMake、Python 3 可用。不要自动付费或改系统安全策略。

打开 Cursor，克隆本仓库：

```bash
git clone https://github.com/wyfsama/zwei-ios-launcher.git
cd zwei-ios-launcher
git status
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-path
cmake --version
python3 --version
```

若 `xcodebuild` 或 `iphoneos` SDK 不可用，先让用户选择完整 Xcode 安装并处理首次启动。不要用未验证的工具链替代，不要让用户提供密码。依赖缺失时优先使用现有 Xcode/CMake/Python 或经用户允许安装免费的官方工具。

先运行宿主机与 iOS 原生控件编译验证：

```bash
python3 -m unittest discover -s tests -v
clang++ -std=c++17 -Wall -Wextra -Werror -pedantic prototype/test_touch.cpp -o /tmp/zwei-touch-test
/tmp/zwei-touch-test
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
xcrun --sdk iphoneos clang++ -std=c++17 -arch arm64 -isysroot "$SDK" -miphoneos-version-min=15.0 -fobjc-arc -c prototype/ios/ZTouchOverlay.mm -o /tmp/ZTouchOverlay.o
lipo /tmp/ZTouchOverlay.o -verify_arch arm64
```

再运行实际 IPA 编译，保留失败日志：

```bash
set -o pipefail
bash scripts/build.sh 2>&1 | tee /tmp/zwei-build.log
python3 scripts/verify_ipa.py dist/Zwei-Offline-unsigned.ipa
(cd dist && shasum -a 256 -c SHA256SUMS)
```

若失败，先看首个实际错误，检查 Xcode SDK、PPSSPP commit 与子模块、目标 arm64、签名开关以及构建设置 TARGET_BUILD_DIR / FULL_PRODUCT_NAME 对应的 app 位置。不要为了通过测试移除验证条件。修复后重新运行对应命令并记录通过/未通过。不要删除用户本地文件/存档，不要将 build 产物、凭据、游戏文件提交 Git。

## 签名安装与真机验收

- 优先按 [AltStore Classic Windows](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) 免费正常个人开发签名；Mac 也可采用 Xcode Personal Team 本机调试。苹果个人团队通常 7 天有效期；不承诺永久免续签。由用户亲自完成 Apple 账户登录、设备信任、Developer Mode、安装。不得收集 Apple 密码/私钥。
- 先不需要商业游戏文件：用 [PPSSPP 官方提供的免费自制程序/测试](https://www.ppsspp.org/legacybuilds/) 验证能启动、离线运行、显示和触控；之后用户本地提供合法 PSP 版镜像（原版 ULJM-05392 1.01，[兼容性报告](https://report.ppsspp.org/game/ULJM05392_1.01) 不是本机保证）。
- 飞行模式连续游玩 ≥15 分钟，记录场景 FPS、卡顿、温度/发热、音频、进出地图、游戏内存档读写，必要时记录设备系统版本和性能设置。保留原始画面比例和存档。
- 接入 UIKit 覆盖层后确认两指/三指可同时移动和攻击、技能按下/释放实际映射正确、无粘键、旋转安全区不遮挡、离开前后台状态干净。不知道具体游戏按键时先验证而非猜测。PSP 控制器接口没有原游戏触控语义，菜单可先用可验证的导航操作；原生直接点选菜单必须有授权及证据才能声称。
- 后续存档：保留手动档/原生游戏存档，自动写入使用独立轮换槽，写成功再标记有效，不承诺系统强杀时一定保存。增加失败/恢复测试后再默认开启。
- 交付须带运行链接、对应 commit、测试结果、IPA 和对应源码；说明哪些功能实际真机验证过，哪些仍是原型。

参考：[技术可行性记录](docs/architecture-feasibility.md)、[PPSSPP iOS 文档](https://www.ppsspp.org/docs/reference/ios-support/)、[D2R Mobile iOS 设计](https://github.com/d2r-mobile/d2r-mobile/blob/main/dm/ios/README.md)。

# 双星物语 1：技术可行性（2026-12-22）

目标：非越狱 iPhone 14 Pro 本地离线运行自持 IPA；原版内容必须由用户合法取得/获得相应授权，不把商业素材、游戏程序或镜像提交到公共仓库。不能把简单换壳称为原生移植。

## 比较
| 路线 | 证据与条件 | 当前判断 |
|---|---|---|
| 原生重编译/重实现 | 需合法原始引擎源码或完整兼容引擎。未找到可核实的 Zwei 完整开源引擎；解包工具不是引擎。 | 暂不作为 MVP，不能声称已实现。 |
| Windows 兼容运行层 | [GOG 正版](https://www.gog.com/en/game/zwei_the_arges_adventure) 为 Windows、DirectX 9.0c。Windows x86 代码和 Win32/D3D API 都要兼容。[Boxedwine](https://github.com/danoon2/Boxedwine) GPL-2.0，可研究解释器；没有验证 Zwei 在 stock iOS 运行。[Madeira](https://github.com/majd/madeira) 明确依赖 JIT；[UTM SE](https://docs.getutm.app/installation/ios/) 无 JIT 但整个系统模拟开销大。 | Windows 保留研究分支；先用合法自有游戏文件确认位数和依赖及桌面兼容，再研究设备端。不承诺性能。 |
| PSP 内嵌运行核心 + 专用交互 | [Falcom PSP 版](https://www.falcom.co.jp/games-data/zwei_psp) 真实发行；MIPS 指令和 PSP API，[PPSSPP iOS](https://www.ppsspp.org/docs/reference/ios-support/) 支持无 JIT 解释运行。[游戏兼容报告](https://report.ppsspp.org/game/ULJM05392_1.01) 非当前 iPhone14Pro 验证。 | 首选**可行性原型**，保留原游戏执行，不声称为原生引擎。现有 Actions 构建 #1 只是基线，无游戏文件。 |

## D2R Mobile 可借鉴什么
[D2R Mobile](https://github.com/d2r-mobile/d2r-mobile/blob/main/README.md) / [iOS 架构](https://github.com/d2r-mobile/d2r-mobile/blob/main/dm/ios/README.md) 提供 MIT 许可兼容层：Switch 和 iPhone 同属 ARM64；离线构建时处理游戏程序，宿主实现 ABI、文件、输入、音频及 Metal 图形接口。不能直接搬到 MIPS 或 Windows x86。可借鉴独立输入状态机、显示和触控分离、平台适配接口、文件导入、设备安全区、测试 harness；不复用商业游戏程序、特定 patch 或素材。

## 交互技术验证
源代码确有 [iOS touch/safe area](https://github.com/hrydgard/ppsspp/blob/v2.0.1/ios/ViewController.mm)、[摇杆与多触点](https://github.com/hrydgard/ppsspp/blob/v2.0.1/UI/GamepadEmu.cpp)、[存档 API](https://github.com/hrydgard/ppsspp/blob/v2.0.1/Core/SaveState.h)。自定义 C++ TouchModel 与运行层解耦，测试多指并发、手指归属、取消/切换状态释放、死区、幅度钳制。在真实游戏验证之前不绑定攻击、技能或切换的具体按键，也不宣称原游戏菜单支持直接点击；PSP 只暴露控制器接口，菜单需导航或以后经合法授权实现游戏感知的入口。

## 验收关卡
1. 基线成功编译、正常签名安装，飞行模式启动免费合法自制程序；不能仅凭 IPA 打包通过算成功。
2. 合法 Zwei 镜像，连续游玩至少 15 分钟；菜单、战斗、音频、进出地图、游戏内存档读写，记录原始 FPS、卡顿、耗电/发热。实际数据才决定是否选 PSP。
3. iOS UI 适配：虚拟摇杆、独立攻击/技能/切换按键、同屏多指、安全区、退出菜单后无粘键；验证命中映射、横屏长宽比，不强行拉伸。
4. 保留原生游戏存档；即时自动存档优先独立轮换槽，写入成功后才标记有效，并保留手动档。后台强杀不保证保存，需真机测试。
5. 对于没有授权游戏数据、真实触屏菜单语义、真机运行/签名及性能测量，当前状态均为待验证。

### 交互实验进度：原生 UIKit 桥（20:37）
- 以安全区域的真实点数计算摇杆物理位移，避免超宽屏横向/纵向灵敏度不一致；宿主机已编译并通过同等物理距离输出一致、旋转重新布局释放按键以及之前全部输入行为测试。
- `prototype/ios/ZTouchOverlay.mm`：原生 UIKit 透明层绘制摇杆、攻击/技能/切换/菜单；由触点编号保持归属，取消、切换菜单或 App 失焦清空输入，非按键区域允许触摸穿过。桥接输出目前仅为状态回调，不是游戏内动作。
- `prototype-check.yml` 尝试用 macOS 的 iPhone SDK 编译出 arm64 Objective-C++ 对象并运行行为测试，不产生或签名 IPA。结果以 Actions 为准。

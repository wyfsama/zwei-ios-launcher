# Zwei Offline（双星物语 1 移动端适配实验）

> 当前构建是 PSP 运行技术基线，不是最终原生手游适配。项目目标、Windows/PSP/AOT 路线比较、验收门槛见 [技术可行性记录](docs/architecture-feasibility.md)。独立触控原型位于 `prototype/`，目前仅通过宿主机测试，尚未接入游戏。
基于 GPL-2.0-or-later 的 PPSSPP v2.0.1，非 Falcom 官方移植。没有游戏镜像、商标图、汉化补丁或 Apple 凭证。使用 PPSSPP 原有触屏和存档功能。

## 构建
本项目仅用于已有合法游戏文件的本地测试。使用 GitHub Actions 的公开仓库标准 macOS runner（免费，但公开须由拥有者同意），手动运行 Build offline iOS launcher。工作流拒绝在私有仓库运行以免花费。产出未签名 arm64 IPA、对应完整源代码压缩包和 SHA256；不能直接安装，需苹果正常个人开发签名。没有游戏文件时启动到原模拟器界面。

## Windows + iPhone
1. [AltStore Classic Windows 官方指南](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows)；使用自己 Apple 账号，在自己的电脑上操作；不要分享密码。免费个人签名通常 7 天，须续签。
2. 安装 IPA 后在 iPhone 打开一次，在 Files / 我的 iPhone 下找到该 App 目录，把自己依法获取的 PSP ISO 或 CSO 拷贝进去，精确命名为 Zwei.iso 或 Zwei.cso。完全关闭 App 再重新打开，会尝试自动加载；没有文件则进入 PPSSPP 文件选择菜单。
3. 初次测试只使用原版 PSP 镜像，开启飞行模式验证能进入游戏、按键正常、读写游戏内存档。通过模拟器暂停菜单手动保存即时存档后，重新打开测试是否自动读取最近的即时存档。自动写即时存档尚未实现；待真机验证再加，不能保证存档无损。
4. 保留游戏内存档，避免只依赖即时存档。不要删除 App 去续签。

## 版权及验证
[Falcom PSP 版官方页](https://www.falcom.co.jp/games-data/zwei_psp)；[PPSSPP 获取游戏](https://www.ppsspp.org/docs/getting-started/how-to-get-games/)；[兼容性报告（ULJM05392 1.01）](https://report.ppsspp.org/game/ULJM05392_1.01)。本项目不提供游戏文件。
PPSSPP 源码：https://github.com/hrydgard/ppsspp/tree/v2.0.1 。保留上游 LICENSE.TXT 与版权声明，修改文件标注日期，二进制与对应完整源代码一并提供。

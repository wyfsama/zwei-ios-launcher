# 双星物语 HD 材质适配（阶段 0）

目标是保留 PSP 原版游戏逻辑、角色视觉身份与美术风格，通过可维护的高清纹理替换包改善人物、场景、道具和字体。不是替换 PPSSPP 引擎，不是提高渲染分辨率的预设，也不是已经完成高清重制。

## 版权、素材与分支

仅使用项目拥有者合法持有、具有相应处理授权的本地游戏文件和纹理。不要下载他人镜像、上传原始/增强后的游戏纹理、游戏音频或存档到本公开仓库。发布包含原作衍生美术的材质包需获得相应授权；本仓库只提供工具与原创测试数据代码。所有生成物建议存到仓库外的本地目录。

## 一次最小验证（Windows 可执行）

1. 用已合法取得的 PSP 游戏文件在官方 PPSSPP 2.0.1 打开游戏。先确认游戏 ID 是 ULJM05392。保留存档，并不要开启非必要的速度优化。
2. Settings → Tools → Developer Tools → Texture Replacement（部分版本在 Graphics）：创建游戏的 textures.ini。先选 xxh64、ignoreAddress=true，确认没有已有的 hash 别名。整个捕获和验证过程保持配置一致。
3. 打开 Save textures，走一段村庄场景，切换两名角色、显示道具栏与对话；关闭保存纹理。只需取样，不需要先玩通整个游戏。
4. 在 PPSSPP 的 Memory Stick 位置找到 PSP/TEXTURES/ULJM05392，其中 textures.ini 和 new/ 是输入。保留原目录；不用把 ISO 交给助手。如需协作，只共享有授权的一小组 PNG 和对应 textures.ini，或者完全在自己的 Windows 上执行以下工具。
5. 从仓库根目录执行（命令为 Windows PowerShell，Python 3.10+；免费依赖，无外部服务）：

    python -m pip install -r tools/hd/requirements.txt
    python tools/hd/textures.py scan "D:\ZweiCapture\ULJM05392" "D:\ZweiCapture\manifest.json"

扫描后 JSON 清单所有图默认 skip。按肉眼识别的用途填写 category: character / map / item / font / ui / effect / other。选择一小组（建议一张场景、角色动画和 UI 字体）；scale 默认为 2，可设 3 或 4；mode 可设 nearest（保持像素和透明边界）/ lanczos（保守平滑、可能改变边缘）/ custom（你已人工增强并验收的材质）。对 custom，把同名 PNG 放进输入目录 reviewed/，尺寸必须为原图的整数倍，且在清单中设置 reviewed_sha256（PowerShell Get-FileHash -Algorithm SHA256，转成小写）。同一组 mip 需要一致的缩放倍率和算法。不能将一张图的 hash 随意替换为另一张。

    python tools/hd/textures.py build "D:\ZweiCapture\ULJM05392" "D:\ZweiCapture\manifest.json" "D:\ZweiHD\pilot" --limit-mib 128
    python tools/hd/textures.py package "D:\ZweiHD\pilot" "D:\ZweiHD\pilot.zip"

工具不下载游戏、不改变原图、不会把增强产物写回原目录，也不进行 AI 模型推理。PNG 是用于效果验证的第一版，不是最终的移动端体积优化。输出的 local-report.json 记录每张图的大小、类别与哈希。估算 RGBA 内存只是粗略上限参考，不等同真机实际显存峰值。

6. 在 Windows PPSSPP 先安装本地 zip 纹理包（或先备份既有配置，再复制包内 textures.ini 与 PNG 到同一游戏的 TEXTURES 目录），打开 Replace textures，关闭 Save textures，重启游戏。确认截图中的视觉对照和无缺字、接缝、动画异常。真机通过后才扩大素材覆盖范围。
7. 在 iPhone 的独立应用内，通过 Files 可访问的对应 PPSSPP Memory Stick 目录安装同一材质包（实际 Documents/PSP 路径需在用户已装的 IPA 核实，不能假定所有构建一致）。启动游戏，开启 Replace textures。若独立 launcher 的设置入口不便访问，再提供无网络、可撤销的材质包导入和经典/HD 切换功能。在实际导入、识别和游戏画面通过之前，不声称 iOS 兼容完成。

## 可选：不等 Windows，在 iPhone 游戏里自动捕获

仅当已经安装并能运行独立 launcher 时使用。源码确认保留了左上角暂停按钮、PPSSPP 纹理捕获后端和 iOS 文件共享；以下操作尚未真机验证。

1. 暂停 → Game Settings → Tools / Developer Tools → Texture Replacement。先确认实际入口存在，创建该游戏的 textures.ini；捕获前使用 xxh64 和 ignoreAddress=true（没有现成的 hash 别名）。如果手机内不能方便地设置或编辑 ini，先使用 Windows 路线，避免产生不匹配的捕获文件。
2. 打开 Save textures，在村庄游玩约 20–30 秒，切换两名角色并显示物品栏与对话，然后关闭 Save textures。捕获的是运行时实际出现的纹理，不是完整游戏所有素材。
3. 在「文件」→「我的 iPhone」→ launcher 对应文件夹下，查看 PSP/TEXTURES/ULJM05392/new（若更改过 Memory Stick 目录则以实际位置为准），确认有至少一个 PNG，并保留对应 textures.ini。
4. 仅需一小组有授权的 PNG 与 ini 进行试验，不需要分享 ISO、存档或游戏音频。原生 HUD 按钮属于 launcher 本身，不在 PSP 游戏纹理捕获范围内。此步骤可以在物品栏真机验证时顺手进行，但不是物品栏测试的必要条件。

## 全游戏适配的验收顺序

- P1：两主角各个动作和方向、村庄一小张地图、物品栏一组图标/字体。验证预乘透明度边缘、贴图接缝、原色、文字。
- P2：分地图/章节捕获与整理，人物、怪物、地图、道具、菜单、字体分组；手工处理动画帧一致性和图集边距。不要自动批准所有素材，也不要用单帧截图冒充完成全套。
- P3：最终移动端打包。验证纹理缺失时原图回退、经典/高清切换，并按真实测量优化 KTX2/UASTC 或其他受支持格式。
- P4：未越狱 iPhone 14 Pro 实机运行，同场景 A/B 对照；记录 15 分钟游玩帧率（原版 30 FPS 可接受）、加载、发热、内存和画面异常；不强制 60 FPS 或永久固定画质。只有视觉、稳定性、授权均符合要求才发布可授权范围内的产物。

目前仅有本地处理工具与合成图测试。未获取实际原版纹理、未生成高清游戏素材包、未通过 PPSSPP 或 iPhone 的实机替换验收。

参考：[PPSSPP 官方纹理替换说明](https://www.ppsspp.org/docs/reference/texture-replacement/)。

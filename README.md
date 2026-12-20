<p align="center"><img src="docs/images/BudsBloom.png" width="112" alt="BudsBloom"></p>
<h1 align="center">BudsBloom</h1>
<p align="center"><strong>让好声音，随心绽放。</strong></p>
<p align="center">在 Mac 菜单栏和桌面查看耳机电量，切换降噪、通透与游戏模式。</p>
<p align="center"><a href="README_EN.md">English</a> · <a href="docs/SUPPORTED_DEVICES.md">支持型号</a> · <a href="https://github.com/luohhua/BudsBloom/releases">更新记录</a></p>

## 下载

支持 macOS Sonoma 14 及以上。在苹果菜单 →「关于本机」查看芯片或处理器。

| Mac | 安装包 |
| --- | --- |
| Apple Silicon (M 系列) | [BudsBloom-arm64.dmg](https://github.com/luohhua/BudsBloom/releases/latest/download/BudsBloom-arm64.dmg) |
| Intel | [BudsBloom-x86_64.dmg](https://github.com/luohhua/BudsBloom/releases/latest/download/BudsBloom-x86_64.dmg) |

应用采用临时签名，未经 Apple 公证。Intel 版尚未经过真机测试。

<p align="center">
  <img src="docs/images/budsbloom-mk2.png" width="360" alt="BudsBloom 实机面板，左耳 91%，右耳 99%，通透模式，游戏模式关闭">
</p>

## 当前版本

**0.4.1** 基于 [HeyBuds](https://github.com/abaichuan1017/HeyBuds) 开发，加入了 MK2 的经典蓝牙 RFCOMM 协议，并将最低部署目标调整为 macOS Sonoma 14.0。

| 功能 | 验证进度 |
| --- | --- |
| 自动识别、连接、读取左右耳电量和模式 | 已在 Apple Silicon、macOS 15.8.2 和 MK2 真机上验证 |
| 充电盒电量 | 已支持解析。耳机未提供有效读数时显示横线 |
| 关闭、降噪、通透、抗风噪及游戏开关 | 降噪与通透已在真机上往返切换，其余仅完成模拟测试 |
| macOS 14、Intel Mac、休眠唤醒 | 尚未实机验证 |

BudsBloom 保留了 [HeyBuds 原有设备目录](docs/SUPPORTED_DEVICES.md) 的 284 条记录，加入 MK2 后共 285 条。目录包含产品 ID、别名和系列匹配规则。其他品牌尚未逐款回归验证。

## 桌面小组件

<p>
  <img src="docs/images/widget-small.png" width="164" alt="BudsBloom small">
  <img src="docs/images/widget-medium.png" width="344" alt="BudsBloom medium">
  <img src="docs/images/widget-large.png" width="344" alt="BudsBloom large">
</p>

上图依次为小、中、大号，使用组件的 SwiftUI 视图和示例读数渲染。未连接耳机时显示 Mac 电量。要读取 MK2 充电盒电量，请开盖放回一只耳机，另一只保持连接。上次盒电量最多保留一小时。大号组件根据耳机支持的功能显示噪声模式与游戏开关，只读设备保留电池列表。点击可能唤起主程序，组件显示可能稍有延迟。

## 安装与注册小组件

[下载 DMG](https://github.com/luohhua/BudsBloom/releases)，适用于 Apple Silicon 和 Intel Mac（macOS 14 及以上）。**小组件仍为实验功能。** 目前仅在一台 macOS 15.8.2 的 Mac 上验证注册成功，未使用 Apple 开发者账号。程序没有绑定这台电脑，其他 Mac 尚未验证。安装包采用临时签名，未经 Apple 公证，系统可能拦截下载的应用或扩展。遇到拦截可从可信源码在本机构建。

1. 退出旧版，将 DMG 里的 BudsBloom.app 拖到「应用程序」，推出磁盘映像。源码构建后，将访达中选中的应用复制到「应用程序」。
2. 从「应用程序」启动一次，允许蓝牙访问。保持菜单栏主程序运行，才能同步耳机状态。
3. 右键点击桌面，选择「编辑小组件」，搜索 BudsBloom，找到 **BudsBloom 电池**，选择小、中或大号添加。

从 0.4.1 起，在「设置 → 小组件管理」查看注册状态。点击「一键注册小组件」或修复按钮后，应用会核对系统记录中的版本和路径。已注册但图库未显示时，可点击「重新注册小组件」，再重新打开图库。注册不会自动把组件放到桌面。

**搜索不到时**，先在终端查看扩展注册记录，核对路径是否指向「应用程序」中的当前版本。

```sh
pluginkit -m -v -p com.apple.widgetkit-extension -i local.budsbloom.app.battery
```

如果没有输出或路径指向旧版本，执行以下命令请求注册并复查。

```sh
pluginkit -a "/Applications/BudsBloom.app/Contents/PlugIns/BudsBloomBattery.appex"
pluginkit -m -v -p com.apple.widgetkit-extension -i local.budsbloom.app.battery
```

重新打开小组件图库。旧组件显示异常时，移除后重新添加。查到注册记录也不保证图库一定显示。主程序通过本机只读接口 127.0.0.1:49176 共享电量和控制状态，同一台 Mac 上的其他进程也能读取。

## 从源码构建

需要 Git、Swift 编译器和 macOS SDK。已验证的组合是 Swift 6.1.2 与 macOS 15.5 SDK。脚本直接调用 `swiftc`，按当前 Mac 的处理器架构构建。

```bash
git clone https://github.com/luohhua/BudsBloom.git
cd BudsBloom
bash scripts/build.sh
open -R .build/bloom/BudsBloom.app
```

构建产物使用本地临时签名，未经 Apple 公证。此分支停用了上游自动更新。更新时在仓库内执行 `git pull --ff-only`，然后重新构建。

## 首次连接

1. 退出 HeyBuds 和 EncoBar，在 Mac 的蓝牙设置中连接 MK2。
2. 启动 BudsBloom，按提示允许蓝牙访问，点击菜单栏耳机图标。
3. 如果音频正常但面板读不到状态，先暂时断开手机或平板与耳机的连接，再点面板底部的刷新按钮。测试中，MK2 仅连接 Mac 时恢复了状态响应。

## 开发与测试

离线测试会重放 MK2 状态帧，检查设备匹配、分包、粘包、校验和及设置回读。模拟写入只发生在内存中。

```bash
bash scripts/bloom.sh test
```

当 Mac 只连接了一副可识别的 MK2 时，可追加真机只读检查。该命令不会切换耳机模式。

```bash
bash scripts/bloom.sh test --live
```

[RoseProtocol.swift](Sources/HeyBudsProtocol/RoseProtocol.swift) 负责指令编码和响应解析。[RoseSession.swift](Sources/HeyBudsBluetooth/RoseSession.swift) 负责查询、重试与写入确认。收到 ACK 后，应用还会重新查询状态，只有返回值与目标一致才确认设置成功。

## 来源与许可

感谢 HeyBuds 提供原生界面和多品牌通信框架，感谢 HyperRose 的 MK2 协议研究。BudsBloom 使用[天依蓝图标](scripts/icons/BudsBloom.svg)。组合发行适用 GPL 第 3 版，详见 [LICENSE](LICENSE) 和 [第三方声明](THIRD_PARTY_NOTICES.md)。

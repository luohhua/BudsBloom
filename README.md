# BudsBloom

[English](README_EN.md) · [从源码构建](#从源码构建) · [验证记录](BudsBloom.md)

BudsBloom 是一款 macOS 菜单栏耳机控制工具。连接 **ROSE BudsFeel MK2** 后，点开菜单栏就能查看左右耳电量、当前噪声模式和游戏模式，还能调节 Mac 输出音量。

<p align="center">
  <img src="docs/images/budsbloom-mk2.png" width="360" alt="BudsBloom 实机面板，左耳 91%，右耳 99%，通透模式，游戏模式关闭">
</p>

## 当前版本

**0.1.0 开发版** 基于 [HeyBuds](https://github.com/abaichuan1017/HeyBuds) 开发，加入了 MK2 的经典蓝牙 RFCOMM 协议，并将最低部署目标调整为 macOS Sonoma 14.0。

| 功能 | 验证进度 |
| --- | --- |
| 自动识别、连接、读取左右耳电量和模式 | 已在 Apple Silicon、macOS 15.8.2 和 MK2 真机上验证 |
| 充电盒电量 | 已支持解析。耳机未提供有效读数时显示横线 |
| 关闭、降噪、通透、抗风噪及游戏开关 | 已通过模拟写入和回读测试，尚未在真机上切换验证 |
| macOS 14、Intel Mac、休眠唤醒 | 尚未实机验证 |

BudsBloom 保留了 [HeyBuds 原有设备目录](docs/SUPPORTED_DEVICES.md) 的 284 条记录，加入 MK2 后共 285 条。目录包含产品 ID、别名和系列匹配规则。其他品牌尚未逐款回归验证。

## 从源码构建

需要 Git、Swift 编译器和 macOS SDK。已验证的组合是 Swift 6.1.2 与 macOS 15.5 SDK。脚本直接调用 `swiftc`，按当前 Mac 的处理器架构构建。

```bash
git clone https://github.com/luohhua/BudsBloom.git
cd BudsBloom
bash scripts/build.sh
open .build/bloom/BudsBloom.app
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

感谢 HeyBuds 提供原生界面和多品牌通信框架，感谢 HyperRose 的 MK2 协议研究。BudsBloom 沿用 HeyBuds 图标和部分上游链接。组合发行适用 GPL 第 3 版，详见 [LICENSE](LICENSE) 和 [第三方声明](THIRD_PARTY_NOTICES.md)。

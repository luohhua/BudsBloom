# BudsBloom 0.1.0

本地开发分支 `budsbloom/rose-sonoma` 基于 HeyBuds 的 `44f8763`。应用标识为 `local.budsbloom.app`。沿用 HeyBuds 图标和原生面板，保留其许可证、版权和第三方声明。原版 Sparkle 更新已停用。原版 GitHub 链接和赞助入口仍指向 HeyBuds 上游。

## 使用

1. 先退出 HeyBuds 和 EncoBar。让 Mac 连接 ROSE BudsFeel MK2。
2. 打开 BudsBloom.app，按系统提示允许蓝牙访问，点击菜单栏耳机图标。
3. 选择关闭、降噪、通透或抗风噪，或切换游戏模式。只有状态读回与目标一致才确认写入。充电盒无有效读数时显示横线。
4. 如果耳机已连接但状态查询超时，先断开手机和平板上的耳机连接，再重试。单设备连接时已读到状态，多设备限制的具体机制尚未确认。

## 构建与验证

从仓库根目录执行。脚本直接使用 swiftc，无需下载 Swift 包。默认使用当前 Mac 架构。输出位于 `.build/bloom/BudsBloom.app`。

```sh
bash scripts/build.sh
bash scripts/bloom.sh test
```

第二条命令检查目录、协议查询、坏帧、分包、粘包、四档模式、游戏开关和回读不匹配。追加 `--live` 后才会读取唯一已连接的 MK2。模拟写入只在内存中进行。原版发布工作流和自动更新脚本不适用于本地分支。

## 改动与边界

- 使用 macOS 14.0 部署目标，Swift 6.1 和 macOS 15.5 SDK 本地构建。Sonoma 使用材质和标准按钮。使用支持新版 API 的工具链构建后可在 macOS 26 上启用相应玻璃控件。
- 保留 284 条目录记录，新增 MK2。只匹配规范化后的 ROSE BudsFeel MK2 和 BudsFeel MK2，并验证厂商服务 UUID。其他同服务型号不可直接写入。
- RoseProtocol.swift 根据 HyperRose 的 MK2 协议和已验证的 79 字节状态样本实现。RoseSession.swift 连接现有 RFCOMMTransport 和 ControlChannel，区分确认与状态，按序列号匹配查询，处理电量与模式推送。
- macOS 15.8.2 Apple Silicon 已验证自动发现、连接、状态读取与面板显示。尚未验证 Sonoma 实机、Intel、真机写入、休眠恢复及全部其他品牌。构建采用本地临时签名，未公证。

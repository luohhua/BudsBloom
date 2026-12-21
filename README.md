<p align="center"><img src="docs/images/BudsBloom.png" width="112" alt="BudsBloom"></p>
<h1 align="center">BudsBloom</h1>
<p align="center"><strong>让好声音，随心绽放。</strong></p>
<p align="center">在 Mac 菜单栏和桌面查看耳机电量，切换降噪、通透与游戏模式。</p>
<p align="center"><a href="README_EN.md">English</a> · <a href="docs/SUPPORTED_DEVICES.md">支持型号</a> · <a href="https://github.com/luohhua/BudsBloom/releases">更新记录</a></p>

## 下载与安装

支持 **macOS Sonoma 14 及以上**。在苹果菜单 →「关于本机」查看芯片或处理器。

| Mac | DMG |
| --- | --- |
| Apple Silicon | [BudsBloom-arm64.dmg](https://github.com/luohhua/BudsBloom/releases/latest/download/BudsBloom-arm64.dmg) |
| Intel | [BudsBloom-x86_64.dmg](https://github.com/luohhua/BudsBloom/releases/latest/download/BudsBloom-x86_64.dmg) |

1. 退出旧版，将 BudsBloom 拖到「应用程序」，推出磁盘映像。
2. 在系统蓝牙设置中连接耳机。启动 BudsBloom，允许蓝牙访问。
3. 点菜单栏的耳机图标，查看电量和当前可用的控制项。

> 应用采用临时签名，未经 Apple 公证。macOS 可能拦截下载的应用或扩展。Intel 版尚未经过真机验证。

## 菜单栏控制

在同一个面板查看左右耳和充电盒电量、调节 Mac 输出音量、切换降噪与通透。设备支持时，还可以打开游戏模式、调整均衡器或配置触控手势。实验性手势写入请先记下原设置。

以下为早期版本的界面截图，当前版本已使用天依蓝配色。可用功能取决于型号、固件和连接状态。

<p align="center">
  <img src="docs/images/home.jpg" width="300" alt="耳机控制面板">
  <img src="docs/images/advanced.jpg" width="300" alt="高级设置">
</p>

### 快速聆听与蓝牙音质保护

| 全局快捷键 | 功能 |
| --- | --- |
| ⌃⇧⌘L | 快速聆听。将当前耳机音量降到原来的 30%，最高 15%。支持通透时同时切换。再按一次或等待 20 秒恢复。 |
| ⌃⇧⌘B | 开关蓝牙音质保护。使用蓝牙输出时，如果系统默认麦克风也是蓝牙设备，尝试改用 Mac 内建麦克风。 |

快速聆听也可从菜单栏面板启动。请先把所选耳机设为系统输出。期间手动调整过的音量或模式会保留，断开连接后可能需要手动恢复。

在「设置 → 聆听与音质」可关闭全局快捷键。音质保护默认关闭，开启后会更改系统默认输入，无法覆盖会议软件单独指定的麦克风。没有内建麦克风时保持原输入。关闭保护时，若仍使用同一蓝牙输出和自动切换的内建麦克风，会尝试恢复原输入。

### 连接提示与设备状态

连接耳机时，浮窗显示可用的电量信息。只支持系统音频控制的设备仍可调节音量。断开后可从面板重新扫描。

<p align="center">
  <img src="docs/images/connection-popup.jpg" width="230" alt="连接电量浮窗">
  <img src="docs/images/connected.jpg" width="230" alt="已连接与音量控制">
  <img src="docs/images/disconnected.jpg" width="230" alt="未连接状态">
</p>

## 桌面小组件

未连接耳机时显示 Mac 电池。连接后，小号显示电量概览，中号横向排列各设备，大号按耳机能力提供快捷控制。下图使用当前 SwiftUI 视图和示例数据渲染。

<p align="center">
  <img src="docs/images/widget-small.png" width="164" alt="小号">
  <img src="docs/images/widget-medium.png" width="344" alt="中号">
</p>

<p align="center">
  <img src="docs/images/widget-large.png" width="320" alt="大号控制面板">
  <img src="docs/images/widget-levels.png" width="320" alt="多档降噪">
</p>

<details>
<summary>更多大号布局 · 头戴式耳机、只读电量、游戏模式</summary>

<p align="center">
  <img src="docs/images/widget-headphones.png" width="240" alt="头戴式耳机">
  <img src="docs/images/widget-battery.png" width="240" alt="电量列表">
  <img src="docs/images/widget-gaming.png" width="240" alt="游戏开关">
</p>

</details>

### 添加和修复

右键桌面 →「编辑小组件」→ 搜索 **BudsBloom** → 选择尺寸添加。保持菜单栏应用运行以同步耳机状态。点击控件可能唤起应用，刷新时间由系统调度。

找不到组件时，打开「设置 → 小组件管理」，检查注册状态，根据提示注册或修复，再重新打开图库。查到注册记录不保证图库一定显示。

## 常见问题

- **可以听歌却读不到状态？** 退出其他耳机控制程序，暂时断开手机或平板，再点击面板的刷新按钮。
- **充电盒显示横线？** 部分耳机只有开盖并放回一只耳机时才上报盒电量。带时钟的数字为上次读数，最多保留一小时。
- **数据如何同步？** 主程序通过本机只读接口 `127.0.0.1:49176` 共享电量、型号和控制状态。同机其他进程也可读取。控制请求由主程序核对当前连接和支持的操作。

## 源码构建与离线测试

安装 Git 和包含 Swift、macOS SDK 的开发工具后执行：

```bash
git clone https://github.com/luohhua/BudsBloom.git
cd BudsBloom
bash scripts/build.sh
bash scripts/bloom.sh test
open -R .build/bloom/BudsBloom.app
```

## 来源与许可

基于 [HeyBuds](https://github.com/abaichuan1017/HeyBuds) 开发，感谢 HyperRose 的协议研究。详见 [GPL 第 3 版](LICENSE) 与[第三方声明](THIRD_PARTY_NOTICES.md)。

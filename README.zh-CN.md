# RoomClimate · 局域网温湿度计

**iPhone + ESP32-C3 + SHT40**　/　[English](README.md)

传感器断线后，屏幕上最后一次测得的 25 °C 还能代表现在的室温吗？这个示例会保留最后读数和接收时间，超过 10 秒未收到有效数据时显示 **Stale（数据已过期）**。恢复后重新绘制曲线，避免在离线时段画出并不存在的趋势。

## 没有开发板也能运行

1. 用 Xcode 15 或更高版本打开 [RoomClimate.xcodeproj](RoomClimate.xcodeproj)，选择 RoomClimate 和 iOS 17 以上模拟器运行。无需安装第三方依赖。
2. 默认进入 Demo 模式，显示 30 个模拟样本。点 **Pause** 等待 10 秒，观察读数变灰，再点 **Resume** 测试恢复。
3. 也可以在 Mac 上运行 `python3 Tools/mock.py`，在同一 Wi-Fi 的 iPhone 上切换到 **Nearby**，允许访问本地网络，选择 **Room Demo**。按 Control-C 停止模拟服务。iPhone 真机运行需要在 Xcode 配置签名团队和自己的 Bundle ID。

## 接入真实传感器

断电后接线，使用带 3.3 V I²C 上拉的 SHT40 模块。先看清开发板引脚标识。

| ESP32-C3 | SHT40 |
| --- | --- |
| 3V3 | VDD |
| GND | GND |
| GPIO5 | SDA |
| GPIO6 | SCL |

1. 在 Arduino IDE 安装 Espressif ESP32 开发板支持包，打开 [RoomNode.ino](Firmware/RoomNode/RoomNode.ino)。选择 ESP32C3 Dev Module，使用原生 USB 时开启 USB CDC On Boot。无需额外传感器库。
2. 不配置 Wi-Fi 也能先测串口。烧录后打开 115200 波特率串口监视器，每两秒显示温湿度。读取或校验失败时检查接线和地址 0x44。总线频率为 100 kHz。
3. 将同目录的 `Secrets.example.h` 复制为 `Secrets.h`，仅在本地副本填写 2.4 GHz Wi-Fi 信息并重新烧录。请勿公开凭据文件或含凭据的固件。
4. iPhone 与开发板连接同一局域网。打开 Nearby，选择串口里显示的设备名，例如 `room-a1b2c3`。找不到时检查本地网络权限、访客网络隔离和路由器组播设置，再点 Rescan。

## 数据如何到达手机

固件对两个测量值分别做 CRC 校验，通过 Bonjour 广播 `_roomclimate._tcp` 服务。iOS 使用 NWBrowser 发现设备，通过 NWConnection 连接。服务端每次返回一行 JSON，末尾是换行符，随后关闭连接。

- 正常数据为 `{"v":1,"celsius":25.00,"humidity":56.50}`。
- 读取失败时返回 `{"v":1,"error":"sensor"}`，不会将上次读数当作新数据。
- App 在前台约每两秒请求一次，超时为四秒。仅在内存保留最近 60 条读数，切换来源时清空。时间为手机接收时间。

本项目适合可信局域网实验。没有身份验证和传输加密，同一局域网的其他设备也可能读取或模拟数据。请勿映射端口到公网。

## 验证范围

在已选择 Xcode 的 Mac 上运行 `bash Tests/run.sh --timing`。测试覆盖 SHT40 数据转换、CRC、C++ 到 Swift 的分包解析、异常数据、历史容量和暂停恢复。完整构建命令见[英文说明](README.md#verify)。

已通过 iOS 真机与模拟器目标的无签名构建、ESP32-C3 固件编译和离线测试。尚未用实物验证传感器读数、局域网发现和 iPhone 界面。

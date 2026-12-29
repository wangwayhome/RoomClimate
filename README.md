# RoomClimate

**A local temperature and humidity monitor for iPhone, ESP32-C3 and SHT40.**  
SwiftUI · Swift Charts · Network.framework · Arduino　/　[中文指南](README.zh-CN.md)

What should a temperature display say when a sensor stops responding? RoomClimate keeps the last reading visible, shows when it arrived and marks it **Stale** after ten seconds. When data returns, the chart starts a new segment instead of drawing a line through the outage.

## Try it without a board

1. Open [RoomClimate.xcodeproj](RoomClimate.xcodeproj) in Xcode 15 or later. Choose the RoomClimate scheme and an iOS 17+ simulator. No packages to install.
2. Run the app. **Demo** starts offline with 30 simulated samples. Tap **Pause** and wait ten seconds, then **Resume** to see recovery.
3. Optional LAN test on a Mac with Python 3: run `python3 Tools/mock.py`. On an iPhone on the same Wi-Fi, choose **Nearby**, allow Local Network access and tap **Room Demo**. Stop the server with Control-C. It advertises simulated readings on your LAN, so use a trusted network.

For a physical iPhone, select your development team in Signing & Capabilities and use a unique bundle ID. The actual board publishes a name like `room-a1b2c3`, not Room Demo. The app only browses after you choose Nearby. It retains up to 60 samples in memory and clears them when you change sources.

## Connect a sensor

Power the board off before wiring. Use a 3.3 V SHT40 breakout with I²C pull-ups to 3.3 V. Check your board's pin labels.

| ESP32-C3 | SHT40 |
| --- | --- |
| 3V3 | VDD |
| GND | GND |
| GPIO5 | SDA |
| GPIO6 | SCL |

Open [RoomNode.ino](Firmware/RoomNode/RoomNode.ino) in Arduino IDE with the Espressif ESP32 core (tested build: 4.0.0). Select ESP32C3 Dev Module and enable USB CDC On Boot for native USB. **No sensor library is required.**

- **USB only:** Without local credentials, the firmware prints readings every two seconds at 115200 baud. Check the sensor address (0x44) and wiring if you see a CRC or read error.
- **Wi-Fi:** Copy `Firmware/RoomNode/Secrets.example.h` to `Secrets.h` in the same folder. Set your 2.4 GHz network and password in the local copy only. Keep that file and compiled firmware private. Upload the sketch to your board. In Nearby, select the name shown in the serial monitor.
- **No results?** Check iOS Settings → Privacy & Security → Local Network. Avoid guest networks that isolate devices. Try Rescan. On macOS, `dns-sd -B _roomclimate._tcp local.` lists advertisements.

## From wire to screen

| Layer | Implementation |
| --- | --- |
| Sensor | [Sensor.h](Firmware/RoomNode/Sensor.h) validates both CRC bytes and converts raw SHT40 samples. |
| Transport | [RoomNode.ino](Firmware/RoomNode/RoomNode.ino) advertises `_roomclimate._tcp` via mDNS. Each TCP connection returns one UTF-8 JSON line and closes. No request body. |
| Reader | [Monitor.swift](iOS/Monitor.swift) uses NWBrowser and NWConnection. It polls about every two seconds, times out after four and retries while active. |
| History | [Climate.swift](iOS/Climate.swift) limits input to 256 bytes before LF, handles partial packets and rejects invalid data. Times are local receipt times. |

A successful frame and a sensor error, each terminated by LF:

```json
{"v":1,"celsius":25.00,"humidity":56.50}
```

```json
{"v":1,"error":"sensor"}
```

**Scope:** Read-only lab demo. Traffic is unencrypted and devices are unauthenticated. Anyone on the LAN can read or imitate a sensor. Keep it on a trusted network without port forwarding. The app does not use a cloud service, analytics, or background collection.

## Verify

From the repository root on a Mac with Xcode selected:

```sh
bash Tests/run.sh --timing
xcodebuild -project RoomClimate.xcodeproj -scheme RoomClimate -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
arduino-cli compile --fqbn esp32:esp32:esp32c3:CDCOnBoot=cdc Firmware/RoomNode
```

The tests pass the actual C++ packet formatter's output into the Swift decoder at every split point. They also cover CRC failures, bounds, malformed packets, the rolling history and timer-driven recovery. Omit `--timing` for a quick run.

**Validation status:** Unsigned iOS device and simulator builds, ESP32-C3 compilation with and without placeholder Wi-Fi configuration, and host tests passed. Physical SHT40 readings, LAN discovery and iPhone UI behavior still need a live test.

[Sensor reference · Sensirion SHT4x datasheet](https://sensirion.com/media/documents/33FD6951/662A593A/HT_DS_Datasheet_SHT4x.pdf)

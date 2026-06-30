# Tertiary WiFi Speed

> Measure your Wi-Fi and cellular **download, upload, ping and jitter** in seconds — a fast, native iOS speed test with a clean dark UI and a saved history of every run.

<a href="https://apps.apple.com/app/tertiary-wifi-speed/id6783438022">
  <img src="https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg" alt="Download on the App Store" height="56">
</a>

[![Platform](https://img.shields.io/badge/platform-iOS%2017%2B-blue.svg)](https://apps.apple.com/app/tertiary-wifi-speed/id6783438022)
[![Swift](https://img.shields.io/badge/Swift-5-orange.svg)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-1575F9.svg)](https://developer.apple.com/xcode/swiftui/)
[![App Store](https://img.shields.io/badge/App%20Store-Live-success.svg)](https://apps.apple.com/app/tertiary-wifi-speed/id6783438022)

![Tertiary WiFi Speed — App Store listing](screenshot.png)

## Features

- 📶 **Real throughput** — measures download and upload by fanning out **multiple parallel
  connections**, the way Ookla and Fast.com do, so it can saturate multi-gigabit Wi-Fi.
- ⏱️ **Latency & jitter** — round-trip ping plus jitter from repeated probes.
- 🔌 **Live gauge** — animated speed dial updates in real time during each phase.
- 🕓 **History** — every test is saved on-device with download, upload, ping and connection type.
- 📡 **Connection aware** — shows whether you're on Wi-Fi or cellular, and flags metered links.
- 💬 **Feedback built in** — send feedback straight to the team via WhatsApp.
- 🌓 **Native dark UI** — built entirely in SwiftUI, designed for iPhone.

## How it works

The app runs its measurements against **Cloudflare's public speed-test backend**
(`speed.cloudflare.com`), the same endpoints behind [speed.cloudflare.com](https://speed.cloudflare.com):

- **Download** — *N* concurrent streaming connections each loop fixed-size chunks, with byte
  counting on a serial queue so totals stay accurate even when chunks from every stream arrive
  at once. A fresh probe and URLSession per run keep repeated tests independent and reliable.
- **Upload** — *N* concurrent loops POST fixed-size payloads to `__up`, timing each completion
  so the figure reflects bytes the server actually received.
- **Latency** — times the round-trip of several tiny `__down?bytes=0` requests, dropping the
  slowest cold-start sample.

A single TCP stream can't fill a fast, high-latency link (the bandwidth-delay product), which is
why the throughput phases fan out across several streams.

## Tech stack

| | |
|---|---|
| **Language** | Swift 5 |
| **UI** | SwiftUI (TabView: Test · History · Feedback · About) |
| **Concurrency** | Swift Concurrency (`async/await`, task groups, actors) |
| **Networking** | `URLSession` against Cloudflare speed-test endpoints |
| **Connectivity** | `NWPathMonitor` (Network framework) |
| **Persistence** | On-device history via `UserDefaults` (Codable) |
| **Min target** | iOS 17.0 |
| **Project gen** | [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`project.yml`) |

## Project structure

```
WiFiSpeed/
├── WiFiSpeedApp.swift      # App entry point
├── ContentView.swift       # Root TabView
├── SpeedTester.swift       # Measurement engine (download/upload/latency)
├── SpeedTestView.swift     # Main test screen + result cards
├── SpeedGauge.swift        # Animated speed dial
├── HistoryStore.swift      # Persisted test history
├── HistoryView.swift       # History list
├── NetworkMonitor.swift    # Wi-Fi/cellular path monitoring
├── FeedbackView.swift      # WhatsApp feedback
└── AboutView.swift         # About / developer info
project.yml                 # XcodeGen project definition
```

## Build & run

```bash
# 1. Generate the Xcode project from project.yml
brew install xcodegen        # if not already installed
xcodegen generate

# 2. Open and run
open WiFiSpeed.xcodeproj
# select an iPhone simulator or device, then ⌘R
```

> Requires Xcode 16+ and iOS 17 or later.

## Developer

Built by **[Tertiary Infotech Academy Pte. Ltd.](https://www.tertiaryinfotech.com)**

## Acknowledgements

- [Cloudflare Speed Test](https://speed.cloudflare.com) — public measurement backend.
- Apple — SwiftUI, Swift Concurrency, and the Network framework.

## License

© Tertiary Infotech Academy Pte. Ltd. All rights reserved.

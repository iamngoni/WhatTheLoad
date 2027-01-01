# WhatTheLoad

WhatTheLoad is a macOS menu bar diagnostics app focused on fast, practical system visibility.

It answers in plain words: what your Mac is busy with, which app is behind it, and what you can do about it.

## Highlights

- **Overview**: the apps behind the load, memory, graphics, network, disk, temperature and battery at a glance
- **CPU and GPU**: every core, performance and efficiency apart, temperature, watts for the whole Mac and the busiest apps
- **Memory**: what uses it, real memory pressure, and what moved to disk
- **Network and Wi-Fi**: live speed, the way from your Mac to the router to the internet, ping, jitter, loss, and a speed test
- **Disk**: reading and writing, caches and logs that are safe to clean, and your largest folders
- **Processes**: search, sort, details, Quit and Force quit
- **Timeline**: a day or a week of readings and everything that happened
- **Battery**: charge, health, cycles, watts and temperature
- **Menu bar**: up to three readings of your choice
- **Alerts**: for a busy or hot CPU, a shaky connection, a full disk and a low battery, with quiet hours
- **Diagnostics export**: everything in one ZIP for support

Graphs show exact values when you point at them, in 1 minute, 5 minutes and 1 hour. Readings your Mac doesn't report are left out.

## Permissions

### Wi-Fi SSID access

macOS can hide SSID unless location permission is granted.

The Wi-Fi screen asks for it. The permission is used for the name only; your location is never read.

- `Allow location`
- `Open Location Settings` fallback when macOS does not show the prompt

Required `Info.plist` keys are included for location usage descriptions.

## Build

### Debug

```bash
xcodebuild -project WhatTheLoad.xcodeproj -scheme WhatTheLoad -configuration Debug build
```

### Release

```bash
xcodebuild -project WhatTheLoad.xcodeproj -scheme WhatTheLoad -configuration Release build
```

Built app path:

```bash
~/Library/Developer/Xcode/DerivedData/WhatTheLoad-*/Build/Products/Release/WhatTheLoad.app
```

## Install

Download the DMG from the [latest release](https://github.com/iamngoni/WhatTheLoad/releases/latest) and drag WhatTheLoad into Applications. Requires macOS 26.2 or later.

Release builds update themselves with [Sparkle](https://sparkle-project.org): they check daily and install once the panel is closed. Use **Check for Updates…** in the right-click menu, or turn automatic updates off in Settings. Development builds never update.

## Publish a release

Needs the Developer ID certificate, a `notarytool` keychain profile and the Sparkle key in the login keychain. Keep the Sparkle key: without it, installed copies reject new versions.

1. Set the new version in `VERSION` and in the Xcode project (`MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`), then merge to `master`.
2. Tag the merge commit `v<VERSION>` and push the tag.
3. Run:

```bash
NOTARY_KEYCHAIN_PROFILE=maccu-notary ./scripts/publish_release.sh
```

It tests, builds, signs and notarizes the app, then publishes the DMG, update ZIP, `appcast.xml` and Homebrew cask.

## Diagnostics Export Contents

- `snapshot.json`: current monitor state
- `timeline_events.json`: recent timeline events
- `metric_snapshots.json`: periodic snapshots
- `process_top.json`: top processes at export time
- `network_diagnostics.json`: route/DNS/incident diagnostics
- `README.txt`: export timestamp and file guide

## Tech Notes

- SwiftUI + Observation (`@Observable` monitors)
- Main monitor coordinator with adaptive polling profile
- Uses macOS APIs: `mach`, `IOKit`, `CoreWLAN`, `Network`, `CoreLocation`, `SystemConfiguration`

## License

MIT (`LICENSE`)

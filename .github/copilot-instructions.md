# Copilot Instructions for Piply

## Overview

Piply is an iOS app that surfaces all videos from the user's Photos library and creates a picture-in-picture representation where videos play in parallel, synchronized by their original capture timestamps and durations.

## User Flow

1. On launch, the app requests Photos library access.
2. Once permission is granted, a timeline view displays all available videos from the library.
3. Videos are arranged and played in parallel as picture-in-picture overlays, synchronized by their original capture timestamps and durations.

## Architecture

Piply is a SwiftUI app targeting iOS, macOS, and visionOS. It uses an Xcode project (not Swift Package Manager) with a single `Piply` target.

- **App entry point:** `App/piplyApp.swift` — standard SwiftUI `@main` `App` struct
- **All source code** lives under the `App/` directory, which is a file-system-synchronized group in Xcode
- **Bundle identifier:** `de.davidochmann.piply`

## Build

```bash
xcodebuild -project Piply.xcodeproj -scheme Piply -destination 'platform=iOS Simulator,name=iPhone 16' build
```

## Key Conventions

- **Swift 5 with strict concurrency:** `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` and `SWIFT_APPROACHABLE_CONCURRENCY = YES` are enabled. All types are implicitly `@MainActor` unless explicitly opted out with `nonisolated`.
- **Deployment targets:** 26.2 across iOS, macOS, and visionOS — use the latest SwiftUI APIs freely.
- **Supported platforms:** iPhone, iPad, Mac, and Apple Vision Pro (`TARGETED_DEVICE_FAMILY = "1,2,7"`). Consider multi-platform layout when adding views.

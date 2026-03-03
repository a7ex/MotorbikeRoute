# MotorbikeRoute
Privacy-first personal app for tracking and replaying motorbike routes.

This is an open source project so everybody can have her/his own route tracker, without fearing, that the location data goes _somewhere_ without your knowledge.

This app is designed for iPhone, iPad and MacOS. Since it is a personal project, I do not need to support old versions.
So it will always use the latest OS version as deployment target, just because I can.

## What this project is
- Main goal: open source app over sensitive location data.
- Record you position (not only when driving motorcycle) and then view the travelled route.
- View as much as possible data about the trip. Time, speed, altitude, you name it.
- The app automatically splits the route into subtracks, if the location doesn't change for a while, or if recording was paused.
- You can see and playback the route on a map, see all single tracking points and Swift Charts with speed and altitude and much more.
- It is a document base app, so tracks can be reopened and recording can continue.
- Optionally the saved routes can be shared to all devices using iCloud.
- Uses SwiftData + iCloud document workflow for day-to-day usage.
- CSV import/export exists, but canonical app path is local/iCloud documents.

## Screenshots

<a href="screens/macOS.png">
  <img src="screens/macOS.png" alt="MacOS" style="max-height: 240px; width: auto; height: auto;">
</a>
<a href="screens/ios1.jpg">
  <img src="screens/ios1.jpg" alt="iOS 1" style="max-height: 240px; width: auto; height: auto;">
</a>
<a href="screens/ios2.jpg">
  <img src="screens/ios2.jpg" alt="iOS 2" style="max-height: 240px; width: auto; height: auto;">
</a>
<a href="screens/ios3.jpg">
  <img src="screens/ios3.jpg" alt="iOS 3" style="max-height: 240px; width: auto; height: auto;">
</a>
<a href="screens/ios4.jpg">
  <img src="screens/ios4.jpg" alt="iOS 4" style="max-height: 240px; width: auto; height: auto;">
</a>
<a href="screens/ios5.jpg">
  <img src="screens/ios5.jpg" alt="iOS 5" style="max-height: 240px; width: auto; height: auto;">
</a>

## Quick start
- Open `MotorbikeRoute.xcodeproj` in Xcode.
- Run scheme `MotorbikeRoute`.
- Tests are written with Swift Testing in `MotorbikeRouteTests`.

## Docs
- [Project overview](Docs/Project-Overview.md)
- [Architecture](Docs/Architecture.md)
- [Data pipeline](Docs/Data-Pipeline.md)
- [Testing baseline](Docs/Testing-Baseline.md)
- [Refactor roadmap](Docs/Refactor-Roadmap.md)

Direction-sensitive slider/icon behavior and performance constraints are documented in the files above and should be treated as refactor guardrails.

## Current status snapshot
- Legacy `NotInUse/` code was removed.
- CSV timestamp format is now strict and canonical:
  - `yyyy-MM-dd HH:mm:ss.SSSS Z`
- Test suite migrated to Swift Testing.
- Latest reported coverage in local run: ~35%, with strong coverage on `TrackedRouteModel`.

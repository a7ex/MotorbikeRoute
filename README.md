# MotorbikeRoute
Privacy-first personal app for tracking and replaying motorbike routes.

## What this project is
- Main goal: open source over sensitive location data.
- Uses SwiftData + iCloud document workflow for day-to-day usage.
- CSV import/export exists, but canonical app path is local/iCloud documents.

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

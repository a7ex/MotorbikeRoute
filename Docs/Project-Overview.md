# Project Overview

## Mission
MotorbikeRoute is a privacy-first personal route tracker.  
Primary goal: keep full control over sensitive location data while still getting useful route playback and analysis.

## Product intent
- Personal utility over app-store polish.
- Data ownership over feature breadth.
- Learn by building (SwiftUI, SwiftData, concurrency, map/visualization workflow).

## Current reality
- Core functionality works: tracking/importing, processing, map replay, basic stats.
- UI/UX still rough (especially toolbar/inspector flow).
- Route processing logic is powerful but dense and should be refactored with tests in place.

## Key decisions already made
- Legacy experimental code in `MotorbikeRoute/NotInUse` was removed.
- CSV handling is strict and canonical (single format):
  - `yyyy-MM-dd HH:mm:ss.SSSS Z`
- Swift Testing is used for unit tests.

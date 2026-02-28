# Project Overview

## Mission
MotorbikeRoute is a privacy-first personal route tracker.  
Primary goal: keep full control over sensitive location data while still getting useful route playback and analysis.

## Product intent
- Personal utility over app-store polish.
- Data ownership over feature breadth.
- Learn by building (SwiftUI, SwiftData, concurrency, map/visualization workflow).
- Performance-first behavior for large route datasets.
- Battery-aware recording behavior on iPhone.

## Current reality
- Core functionality works: tracking/importing, processing, map replay, basic stats.
- UI/UX still rough (especially toolbar/inspector flow).
- iPhone UI needs focused layout cleanup due to limited screen space.
- Route processing logic is powerful but dense and should be refactored with tests in place.

## Slider and Direction Model (Current Quirk)
- Slider semantics currently follow a north-up map assumption.
- If the route time axis is left-to-right on screen, slider is "normal":
  - low value on the left, high value on the right.
- If the route time axis is right-to-left on screen, slider is inverted:
  - high value at slider `0`, low value at slider `1`.
- This keeps marker motion aligned with slider drag direction.
- Bike icon orientation is coupled to the same rule:
  - left-to-right uses `motorbikeLTR`
  - right-to-left uses `motorbikeRTL`
- Future direction: evolve this from cardinal/north-up assumptions to true screen-space comparison of start/end points.

## Key decisions already made
- Legacy experimental code in `MotorbikeRoute/NotInUse` was removed.
- CSV handling is strict and canonical (single format):
  - `yyyy-MM-dd HH:mm:ss.SSSS Z`
- Swift Testing is used for unit tests.

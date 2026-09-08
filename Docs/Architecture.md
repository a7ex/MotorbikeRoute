# Architecture

## Top-level structure
- `MotorbikeRoute/Application`
  - App entry, document setup, macOS commands.
- `MotorbikeRoute/Presentation`
  - SwiftUI views (`TrackedRoute`, map view, inspector, charts).
- `MotorbikeRoute/Business`
  - Domain logic (`TrackedRouteModel`, `ProcessedTrackPoint`, location tracking).
- `MotorbikeRoute/Persistence`
  - SwiftData model and schema (`TrackPoint`, migration plan).
- `MotorbikeRoute/Helper`
  - CSV helpers, formatters, utility helpers.

## Runtime flow (high level)
1. App opens as a document-based app (`DocumentGroup`).
2. Data comes from SwiftData (or CSV/GPX import).
3. `ProcessedTrackPoint.processedTrackpoints(...)` compacts/splits raw points.
4. `TrackedRouteModel` drives map polyline, slider, marker, info text, subtrack selection, animation.
5. Views observe model state and render map + inspector list/chart.

## Direction-dependent UI behavior
- Slider direction and bike icon direction are derived from route time-axis orientation in a north-up map interpretation.
- Current coupling:
  - Time axis left-to-right -> normal slider mapping + `motorbikeLTR`.
  - Time axis right-to-left -> inverted slider mapping + `motorbikeRTL`.
- This logic is intentionally centralized so future work can replace north-up assumptions with screen-space (`map projection -> screen coordinates`) start/end comparison.

## Core components
- `TrackedRouteModel`:
  - Main state container and behavior orchestrator.
  - Handles region filtering, slider mapping, animation timer, info text.
- `ProcessedTrackPoint`:
  - Workhorse preprocessing (speed, distance, marker text, split/stop logic).
- `SegmentedRoute` / `SplitThresholds`:
  - Result of the split (subtracks plus excluded points) and the sampling-rate
    relative thresholds it uses.
- `TrackPoint+CSV`:
  - Import/export boundary for text-based route data.
- `TrackPoint+GPX`:
  - Import/export boundary for GPX 1.0/1.1 route data.
- `TrackPoint+RouteFile`:
  - Picks the parser for a file on disk (`RouteFileFormat`) and owns the
    security-scoped read.

## Architectural pain points
- `TrackedRouteModel` has many responsibilities.
- Some async/timer flows can be tightened for clearer actor/concurrency boundaries.
- Presentation logic and model logic are still somewhat intertwined.
- Direction logic (slider + icon) is nuanced and should remain explicit and well-tested during refactors.

## Non-functional constraints
- Performance is a first-class requirement: route handling must stay efficient for large datasets.
- iPhone record mode must minimize unnecessary work to protect battery life during long rides.

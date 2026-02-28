# Data Pipeline

## Data sources
- Live tracking (iOS) via `LocationTracker` -> SwiftData `TrackPoint`.
- CSV import via `[[ProcessedTrackPoint]](csvString:)` / `csvFilePath`.
- Existing document data via SwiftData query.

## Canonical CSV format
- Timestamp format is strict:
  - `yyyy-MM-dd HH:mm:ss.SSSS Z`
- Parser intentionally rejects non-canonical timestamp formats.

## Processing stages
1. Parse raw `TrackPoint` rows.
2. Deduplicate adjacent equal timestamps (`cleaningDuplicateDates()`).
3. Sort by timestamp.
4. Convert to `ProcessedTrackPoint`:
  - Coordinate, distance to previous point, speed estimate, marker text.
5. Segment into subtracks based on pauses/stops and filters.
6. Expose processed arrays to `TrackedRouteModel`.

## What optimization is trying to achieve
- Smooth route despite GPS jitter.
- Reasonable speed estimates per point.
- Detect short and long stops.
- Split tour into meaningful sections (e.g., traffic stop vs gas break).
- Keep data compact and practical for visualization/replay.
- Preserve subsecond timing fidelity because speed calculations depend on it.

## Playback axis mapping constraints
- Playback and slider behavior depend on the route time axis orientation.
- Today this is implemented with a north-up assumption.
- Mapping is not just cosmetic: slider direction and bike icon direction must stay aligned so drag direction matches marker motion.
- Long-term target is screen-space orientation (compare projected start/end points), independent of cardinal direction.

## Performance and energy constraints
- The app should assume large route datasets and avoid avoidable allocations or repeated full-array passes in hot paths.
- Record mode on iPhone should favor defensive, low-overhead processing to reduce battery drain.

## Known tradeoffs
- Aggressive compaction can alter exact point counts.
- Segment boundaries can shift as heuristics evolve.
- Tests should prefer behavioral assertions over brittle exact counts where compaction is expected.

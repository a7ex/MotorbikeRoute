# Data Pipeline

## Data sources
- Live tracking (iOS) via `LocationTracker` -> SwiftData `TrackPoint`.
- CSV import via `[[ProcessedTrackPoint]](csvString:)`.
- GPX import via `[[ProcessedTrackPoint]](gpxData:)` / `gpxString:`.
- Either format from disk via `[[ProcessedTrackPoint]](routeFilePath:)`, which
  dispatches on the file extension and falls back to sniffing for a `<gpx` root.
- Existing document data via SwiftData query.

## Canonical CSV format
- Timestamp format is strict:
  - `yyyy-MM-dd HH:mm:ss.SSSS Z`
- Parser intentionally rejects non-canonical timestamp formats.

## GPX formats
- Both schema revisions are read: GPX 1.0 and 1.1. Only GPX 1.1 is written.
- Three kinds of geo data may appear in a file, and they are preferred in this
  order: `<trk>`/`<trkseg>`/`<trkpt>`, then `<rte>`/`<rtept>`, then `<wpt>`.
  Waypoints are only used when a file has neither a track nor a route, since
  many track files carry unrelated POI waypoints.
- Vendor extensions (e.g. Garmin `TrackPointExtension`) are skipped.
- Timestamps are read as `xsd:dateTime`, with or without fractional seconds and
  with either `Z` or a numeric UTC offset; they are written with milliseconds.
- Export writes one `<trkseg>` per run of points inside a single `<trk>`: one
  per subtrack, plus one for each stretch of excluded points between them.
- **Synthetic timestamps:** planned routes usually carry no `<time>` at all,
  while the whole pipeline is time-driven. Untimed points get an interval
  derived from the distance to the previous point at a nominal 50 km/h, clamped
  to 1–4 s. The upper bound keeps the pipeline from reading sparse sampling as a
  stop. Untimed segments are separated by 120 s so they still split into
  subtracks. Any duration or speed reported for such a file is synthetic.

## Processing stages
1. Parse raw `TrackPoint` rows.
2. Deduplicate adjacent equal timestamps (`cleaningDuplicateDates()`).
3. Sort by timestamp.
4. Convert to `ProcessedTrackPoint`:
  - Coordinate, distance to previous point, speed estimate, marker text.
5. Segment into subtracks based on pauses/stops and filters.
6. Expose processed arrays to `TrackedRouteModel`.

## Segmentation thresholds
- The two gaps the split reacts to are **relative to how densely a track was
  sampled**, not absolute: `SplitThresholds` scales them by the 90th percentile
  of the intervals the track actually has.
  - `possibleStop = max(4 s, 2 × p90)`
  - `newSubtrack  = max(90 s, 6 × p90)`
- For the app's own ~1 Hz recording the percentile is 1 s, so both collapse to
  the original constants and recorded routes segment exactly as before.
- The percentile is deliberate rather than a median: a planned route is sampled
  irregularly — dense through towns, sparse on motorways — and a median would be
  dragged down by the dense stretches, leaving the sparse ones looking like
  stops. Measured against 1 Hz constants such a route was torn into ~20
  subtracks with roughly a third of its points discarded.

## Nothing is discarded
- Segmenting returns a `SegmentedRoute`: the `subtracks` to draw, plus every
  point left out of them in `excluded` (stops, and stretches too short to show).
- Excluded points stay out of the map and the statistics, but remain part of the
  document and of anything written to a file, so import → export → import
  reproduces a route instead of eroding it.
- `ProcessedTrackPoint.processedTrackpoints(from:)` is still available and
  returns only the subtracks.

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

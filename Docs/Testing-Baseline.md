# Testing Baseline

## Framework
- Swift Testing (`import Testing`, `@Test`, `#expect`, `#require`).

## Current focus
- Protect the workhorse route processing path before refactoring.
- Ensure CSV behavior is deterministic and strict.
- Validate key `TrackedRouteModel` transitions.
- Keep direction-sensitive slider behavior and bike icon direction stable.

## Covered areas
- `ProcessedTrackPoint`:
  - Sorting, deduplication, split on large gaps, stop-cluster split behavior, short-track discard.
- `TrackedRouteModel`:
  - Route loading, subtrack filtering, slider behavior, marker updates, animation toggle, region recalculation behavior.
- `TrackPoint+CSV`:
  - Strict format parse/reject rules, malformed-row handling, roundtrip behavior, canonical export timestamp format.

## Coverage snapshot
- Latest reported run: ~35% overall.
- `TrackedRouteModel` reported much higher local coverage (~69%).

## Test writing guidance
- Prefer safe assertions:
  - Use `first`, `dropFirst().first`, `#require` over direct `[index]` access.
- Prefer behavior assertions over hardcoded point counts in compaction-heavy paths.
- Keep synthetic fixtures small, deterministic, and timestamp-stable.
- Add explicit tests for direction-axis invariants:
  - left-to-right time axis -> normal slider + `motorbikeLTR`
  - right-to-left time axis -> inverted slider + `motorbikeRTL`

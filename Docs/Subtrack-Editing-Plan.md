# Plan: persisted, editable subtracks

Status: draft, not started.

## Goal

Segment a route **once**, store the result, and let the user correct it by hand
(merge two subtracks, split one at a chosen trackpoint) instead of having the
segmentation recomputed from timestamps on every load.

## Why

- Auto-splitting is a heuristic. It is now sampling-rate relative and much
  better behaved, but it will still be wrong sometimes, and today there is no
  way to correct it.
- Any future "append a planned leg as a new subtrack" feature needs subtracks to
  be durable. Right now an appended leg would be re-segmented away on reload.

Explicit non-goal for this plan: route planning itself. See the note at the end.

### Not a reason: loading speed

Measured on the `Route.csv` fixture (37,169 points):

| | |
|---|---|
| Full `segmentedRoute` | 0.319 s |
| Per-point precompute only | 0.179 s |
| …of which date formatting | 0.047 s |

Skipping the split saves at most ~0.14 s, and even that overstates it because
the "precompute only" figure also skips `cleaningDuplicateDates()` and the sort,
which are still needed. The doc comment in `ProcessedTrackPoint` claiming
"4 seconds for 40K trackpoints" is stale and should be removed.

Do this for correctness and editability. The speed win is imperceptible.

## Data model

Add one optional property to the `TrackPoint` SwiftData model:

```swift
var subtrackID: Int?
```

Three states are needed, and one optional column encodes all three:

| Stored value | Meaning |
|---|---|
| `nil` | Not yet segmented. Segment it. |
| `-1` | Segmented, deliberately excluded (a stop, or a stretch too short to show). |
| `>= 0` | Belongs to that subtrack. |

The sentinel is hidden behind a computed property so `-1` never leaks into call
sites:

```swift
enum SubtrackAssignment: Equatable {
    case unassigned
    case excluded
    case member(Int)
}

extension TrackPoint {
    var assignment: SubtrackAssignment { get set }
}
```

`nil` deliberately means "needs segmenting" rather than "excluded", so that a
freshly recorded point and a never-segmented document are the same case and are
handled by one rule.

### Migration

- No CloudKit: the entitlements only carry sandbox + user-selected files, so the
  CloudKit rules in `AGENTS.md` (optional relationships, no `@Attribute(.unique)`)
  do not bind here.
- Adding an optional property is a lightweight migration. Bump
  `MotorbikeRouteVersionedSchema` to `2.0.0` and add the stage.
- Existing documents get `nil` everywhere, which reads as "never segmented" and
  therefore behaves exactly as today. Clean upgrade path, no data touched.

## Segmentation flow

Replace "always compute" with "compute only what is unassigned":

1. Load points sorted by timestamp.
2. Find each maximal run of points whose `assignment` is `.unassigned`.
3. No unassigned runs → trust the stored IDs completely. No splitting.
4. Everything unassigned → today's behaviour: run the auto-splitter over the
   whole route, then **persist** the resulting IDs.
5. Some unassigned → run the auto-splitter over that run only. Join the result
   to the neighbouring subtrack when the time gap to it is below
   `SplitThresholds.newSubtrack`; otherwise give it fresh IDs (`max + 1`).

Step 5 is what makes **continued recording** work. The app can reopen a document
and keep recording; those new points arrive with `nil`. Without this rule they
would never be segmented and would silently vanish from the map.

## Stable IDs versus display order

Today `TrackedRouteModel.SubTrack.id` *is* the array index:

```swift
private func filterTracksPoints(by subTrack: SubTrack) -> [ProcessedTrackPoint] {
    return trackpointsByTrack[subTrack.id]      // index, not identity
}
```

Once IDs are persisted and edited this breaks: merging leaves gaps, so the ID
stops matching the array position and this indexes out of range.

- `SubTrack.id` becomes the **stored** `subtrackID` — stable across edits.
- Display order is derived by sorting subtracks on their first timestamp.
- Lookup becomes an ID lookup, never `trackpointsByTrack[id]`.

Merging A and B assigns all their points A's ID. Splitting assigns the tail a
fresh unused ID. Nothing else is renumbered — the point of stable IDs.

## File formats

### CSV

A fifth tab-separated field, written always, read leniently:

```
timestamp \t lat \t lon \t alt \t subtrackID
```

- 4 fields, or an empty 5th → `nil`
- `-1` → excluded
- `>= 0` → subtrack

The strict timestamp format is unchanged. Reading stays backward compatible.

**Consequence to accept:** the current parser requires exactly 4 fields, so files
written by the new version will *not* open in older builds.

### GPX

- Export keeps one `<trkseg>` per subtrack, and additionally writes our own
  namespaced extension per point so a round trip is lossless:

  ```xml
  <extensions><mbr:subtrack>3</mbr:subtrack></extensions>
  ```

  Other applications ignore unknown extensions, so the file stays interoperable.
- Import uses that extension when present. **Foreign GPX segmentation is not
  trusted** — a file without our extension is always auto-split, exactly as
  today. A recording exported by another device is usually one big `<trkseg>`,
  and adopting that as a single subtrack would lose the auto-splitting that
  currently works well.

This also removes the round-trip asymmetry introduced when excluded points began
being written as their own `<trkseg>`: with the extension, a stop comes back as
a stop rather than as a new subtrack.

## UI

- **Sidebar:** multi-select subtracks, "Merge". Restricted to subtracks adjacent
  in display order. A merge absorbs any excluded points lying between them,
  which is exactly what is wanted when a stop was detected wrongly.
- **Split:** at a *trackpoint*, not a map coordinate — subtracks are
  time-ordered, and the slider plus selected trackpoint is already the natural
  picker. "Split here" on the current point.
- **Exclude / include:** let a subtrack be pushed to excluded and back.
- **Recompute segmentation:** an escape hatch that clears all IDs and re-derives,
  discarding manual edits.
- Undo: `modelContext.undoManager` should cover these edits; needs checking.

## Testing

- Migration: a v1 document opens, every point `nil`, and segments as before.
- Idempotence: segment, save, reload → identical subtracks, no recomputation.
- Continued recording: appending points re-segments only the tail.
- Merge/split invariants: no point is ever lost; IDs stay unique; display order
  stays time-ordered.
- CSV: 4-field and 5-field rows both parse; IDs survive a round trip.
- GPX: IDs and excluded flags survive a round trip; a foreign file without the
  extension is still auto-split.
- Regression: `Route.csv` still yields 36,285 coords and 17 subtracks.

## Order of work

Each phase is shippable on its own.

1. **Model + migration.** Add `subtrackID`, `SubtrackAssignment`, schema 2.0.0.
   Still compute on every load, but persist the result. No visible change.
2. **Trust stored IDs.** Skip computation when nothing is unassigned; handle the
   recorded tail. This is where behaviour actually changes.
3. **Formats.** CSV 5th column, GPX extension, round-trip tests.
4. **UI.** Merge, split, exclude/include, recompute.

## Open questions

1. **Collection shape.** Keep `subtracks: [[ProcessedTrackPoint]]` and look the
   ID up from the points, or introduce `struct Subtrack { let id: Int; var
   points: [...] }`? The struct is the more honest model but touches
   `TrackedRouteModel`, the statistics, the views and the existing tests.
2. **GPX extension or simplicity?** The `mbr:` extension is lossless but is
   custom. The alternative is to accept that stops come back as subtracks after
   a GPX round trip, and rely on CSV when fidelity matters.
3. **Interior unassigned runs.** The join rule in step 5 is proposed but
   unverified — is joining on `newSubtrack` the right threshold, or should an
   interior run simply inherit the preceding subtrack's ID?
4. **Old-build CSV compatibility.** Accept that new exports do not open in older
   builds, or relax the old parser first and ship that separately?
5. Should "Recompute segmentation" be per-document or also per-subtrack?

## Related

Route planning inside the app (MapKit `MKDirections`) was investigated and set
aside: no waypoints API, ~50 requests before throttling, no motorcycle profile,
and no elevation data. Planning stays in Kurviger with GPX import. If an
"append a leg" feature is ever built, it depends on this plan being done first.

# Refactor Roadmap

## Goal
Increase maintainability without changing expected route-processing behavior.

## Priority order
1. `TrackedRouteModel` decomposition (highest value)
2. Concurrency/timer hardening
3. macOS/iOS UI flow polish
4. Documentation and small UX improvements

## Step 1: Decompose `TrackedRouteModel`
- Extract focused responsibilities into extensions or helper types:
  - Region filtering/info text calculations
  - Slider/marker synchronization
  - Animation lifecycle
  - Subtrack derivation
- Keep public model API stable while extracting internals.
- Keep direction-axis rules explicit during extraction:
  - slider orientation and icon orientation must remain coupled.

## Step 2: Concurrency hygiene
- Remove avoidable `DispatchQueue.main.async` hops in actor-isolated code paths.
- Audit timer lifecycle and cancellation semantics.
- Keep model updates deterministic for testability.

## Step 3: UI/UX pass (after logic stability)
- Revisit toolbar/menu behavior (especially macOS commands).
- Tighten inspector ergonomics (list/chart switching, empty states).
- Improve visual polish while preserving personal-use simplicity.
- Add dedicated iPhone layout pass (small-screen constraints are currently the roughest area).

## Step 4: Testing growth targets
- Add assertions for info text/marker text formatting.
- Add boundary tests for region filtering and animation progress.
- Keep integration-level tests thin and deterministic.
- Add directionality matrix tests for:
  - normal vs inverted slider mapping
  - `motorbikeLTR`/`motorbikeRTL` icon choice
  - future screen-space orientation adapter (when introduced)

## Step 5: Orientation model upgrade (future)
- Introduce a screen-space orientation strategy:
  - derive start/end relative x-position from rendered coordinates.
- Decouple from north-up/cardinal assumptions while preserving current UX intent.
- Keep fallback path to current north-up logic until behavior parity is verified.

## Guardrails
- Do not relax strict CSV timestamp format.
- Do not reintroduce legacy dead code paths.
- Preserve privacy-first defaults and local-data control.
- Treat performance and battery impact as acceptance criteria, not afterthoughts.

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

## Step 2: Concurrency hygiene
- Remove avoidable `DispatchQueue.main.async` hops in actor-isolated code paths.
- Audit timer lifecycle and cancellation semantics.
- Keep model updates deterministic for testability.

## Step 3: UI/UX pass (after logic stability)
- Revisit toolbar/menu behavior (especially macOS commands).
- Tighten inspector ergonomics (list/chart switching, empty states).
- Improve visual polish while preserving personal-use simplicity.

## Step 4: Testing growth targets
- Add assertions for info text/marker text formatting.
- Add boundary tests for region filtering and animation progress.
- Keep integration-level tests thin and deterministic.

## Guardrails
- Do not relax strict CSV timestamp format.
- Do not reintroduce legacy dead code paths.
- Preserve privacy-first defaults and local-data control.

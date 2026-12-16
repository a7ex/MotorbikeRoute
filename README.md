# MotorbikeRoute
Privacy-first personal app for tracking and replaying motorbike routes.

This is an open source project so everybody can have her/his own route tracker, without fearing, that the location data goes _somewhere_ without your knowledge.

This app is designed for iPhone, iPad and MacOS. Since it is a personal project, I do not need to support old versions.
So it will always use the latest OS version as deployment target, just because I can.

## What this project is
- Main goal: open source app over sensitive location data.
- Record you position (not only when driving motorcycle) and then view the travelled route.
- View as much as possible data about the trip. Time, speed, altitude, you name it.
- The app automatically splits the route into subtracks, if the location doesn't change for a while, or if recording was paused.
- You can see and playback the route on a map, see all single tracking points and Swift Charts with speed and altitude and much more.
- It is a document base app, so tracks can be reopened and recording can continue.
- Optionally the saved routes can be shared to all devices using iCloud.
- Uses SwiftData + iCloud document workflow for day-to-day usage.
- CSV and GPX import/export exist, but canonical app path is local/iCloud documents.

## Screenshots

<img src="screens/macOS.png" alt="MacOS" style="max-height: 240px; width: auto; height: auto;"><img src="screens/ios1.jpg" alt="iOS 1" style="max-height: 240px; width: auto; height: auto;"> <img src="screens/ios2.jpg" alt="iOS 2" style="max-height: 240px; width: auto; height: auto;"> <img src="screens/ios3.jpg" alt="iOS 3" style="max-height: 240px; width: auto; height: auto;"> <img src="screens/ios4.jpg" alt="iOS 4" style="max-height: 240px; width: auto; height: auto;"> <img src="screens/ios5.jpg" alt="iOS 5" style="max-height: 240px; width: auto; height: auto;">

## Quick start
- Open `MotorbikeRoute.xcodeproj` in Xcode.
- Run scheme `MotorbikeRoute`.
- Tests are written with Swift Testing in `MotorbikeRouteTests`.

## Contributing and coding conventions

Coding conventions for this project live in [AGENTS.md](AGENTS.md) — deployment target,
Swift/SwiftUI/SwiftData idioms, testing and SwiftLint expectations. `CLAUDE.md` just points there.

### Agent skills

The generic Swift, SwiftUI, SwiftData and concurrency rules are maintained as installable
agent skills by Paul Hudson (Hacking with Swift). They are pinned by hash in
`skills-lock.json`, which is committed. The skills themselves are not: they install into
`.agents/skills/`, with `.claude/` holding local settings and a `skills/` folder of symlinks
into `.agents/skills/`. Both directories are gitignored.

All of the following need Node.

**Restore the pinned skills on a fresh clone** — reads `skills-lock.json`, no arguments:

```sh
npx skills experimental_install
```

That command is still flagged experimental upstream. If it fails, install the four skills
directly:

```sh
npx skills add https://github.com/twostraws/swift-concurrency-agent-skill --skill swift-concurrency-pro
npx skills add https://github.com/twostraws/swift-testing-agent-skill     --skill swift-testing-pro
npx skills add https://github.com/twostraws/swiftdata-agent-skill         --skill swiftdata-pro
npx skills add https://github.com/twostraws/swiftui-agent-skill           --skill swiftui-pro
```

Add `-a claude-code` to target one agent, or `-g` to install into your user directory
instead of this project. In Claude Code you can install them as plugins instead, e.g.:

```sh
/plugin marketplace add twostraws/Swift-Concurrency-Agent-Skill
/plugin install swift-concurrency-pro@swift-concurrency-agent-skill
```

**Check for and apply updates:**

```sh
npx skills check           # report which skills have newer versions
npx skills update          # apply updates to all skills
npx skills update <name>   # a single skill, e.g. swiftui-pro
npx skills list            # show what is installed
```

Commit the resulting `skills-lock.json` change so everyone tracks the same skill versions.

> **Claude Code needs symlinks that the installer does not create.** Both `npx skills add`
> and `npx skills experimental_install` populate `.agents/skills/` but may leave out
> `.claude/skills/` entirely — and Claude Code only reads the latter, so the skills stay
> invisible. Recreate the links from the repository root with:
>
> ```sh
> mkdir -p .claude/skills
> for skill in .agents/skills/*/; do
>   name=$(basename "$skill")
>   ln -sfn "../../.agents/skills/$name" ".claude/skills/$name"
> done
> ```
>
> The links are relative on purpose, so they survive the repository being moved.

## Docs
- [Agent guide / coding conventions](AGENTS.md)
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

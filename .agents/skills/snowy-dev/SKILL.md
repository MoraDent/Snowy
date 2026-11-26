---
name: snowy-dev
description: Implement, review, and verify changes to the Snowy Flutter clinic application while preserving its Cubit architecture, SQLite patient data, and Arabic RTL design. Use for Snowy development tasks, not unrelated Flutter projects.
---

# Snowy development

## Locate and inspect
- This skill lives in Snowy's .agents/skills/snowy-dev directory so it is in the
  repository discovery path when Snowy is opened directly as the project root.
- Locate the app root containing pubspec.yaml with package name snowy_clinic.
  From this skill directory, the app root is ../../..; do not assume the current
  directory is the parent workspace.
- Read applicable AGENTS.md files, the app README, and relevant source/tests.
- Read 05-documentation/Snowy/Architecture.md relative to the parent workspace
  when changing architecture or data flow and that document is available.
  Treat current source as authoritative if documentation has drifted.
- Inspect existing changes and preserve user work.
- Respect proposal-only and read-only requests; do not run commands that write
  caches or generated files during those requests.

## Plan the smallest compatible change
- Identify the user-visible outcome and the affected patient-data, state,
  persistence, or layout behavior.
- Preserve UI -> Cubit -> repository contract -> SQLite implementation.
- Reuse the current theme, shared widgets, validation, and repository injection.
- For major design or architecture decisions, prepare a reviewable proposal
  before expanding implementation.
- Load [verification.md](references/verification.md) when planning or performing
  tests, database changes, UI verification, or final review.
- Select verification proportional to the change: documentation review for docs,
  focused checks and appropriate analysis for isolated code changes, broader
  regression coverage for persistence, migrations, cross-feature state, or major UI.

## Use the installed Flutter/Dart skills selectively
Read the relevant installed SKILL.md before applying it:
- dart-run-static-analysis for analyzer diagnostics.
- dart-add-unit-test for validation, normalization, repository, and Cubit tests.
- flutter-add-widget-test for forms, navigation, and RTL interactions.
- flutter-fix-layout-issues when diagnosing actual constraint or overflow errors.

Use these skills from the available dart-flutter plugin catalog.
If a skill is unavailable, say so and use the documented CLI/test approach.
Adapt general examples to Snowy's existing architecture and dependencies.
Keep flutter_test and existing hand-written fakes unless another dependency is
needed by the task. Do not add Mockito, bloc_test, or code generation by default.

## Implement and verify
- For a bug, reproduce the affected behavior with a focused test when practical.
- Change only the relevant production code and tests within the authorized scope.
- Follow the verification reference for patient invariants, SQLite upgrades,
  state transitions, RTL checks, and command execution.
- Inspect the final diff for accidental dependency changes, generated artifacts,
  sensitive data, unrelated edits, and weakened assertions.
- Report actual results and remaining limitations. A planned check is not a
  completed check; never claim a check passed unless it actually ran.

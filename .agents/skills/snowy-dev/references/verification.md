# Snowy Engineering & Quality Workflow

Use this reference for verification under [Snowy's repository rules](../../../../AGENTS.md).
The owner decision and current acceptance state are in the [engineering decision log](../../../../docs/engineering/decisions.md).

## Execution environment
Run commands from the Snowy application root containing pubspec.yaml, whether
Snowy was opened directly or through the parent workspace's 03-apps/Snowy folder.

Use the existing project-local tools:
- .\.tooling\flutter-sdk\bin\flutter.bat
- .\.tooling\flutter-sdk\bin\dart.bat

These paths and the Flutter wrapper's flutter_real.bat target were present when
this workflow was installed. Check availability before running future checks.
Do not modify SDK files or switch SDKs automatically.
Do not run pub get for an unchanged dependency graph when resolution is valid.
If dependency resolution is required, start with:

```powershell
.\.tooling\flutter-sdk\bin\flutter.bat pub get --offline
```

Report missing cached dependencies instead of silently downloading or upgrading.
Flutter commands may write build/cache files even with --no-pub.

## Proportional verification
- Documentation-only changes: review content, relative links, paths, and scope.
  For skill changes, run the installed skill-creator scripts/quick_validate.py
  against .agents/skills/snowy-dev using an available Python with PyYAML.
  Do not install dependencies without authorization. No Flutter analysis, tests,
  or builds are required for documentation-only work.
- Small isolated code changes: run the affected tests, check formatting of changed
  Dart files, and run appropriate static analysis. Expand coverage if dependencies
  or results reveal a wider impact; a full suite is not automatic for every edit.
- Patient persistence, SQLite migrations, cross-feature state changes, or major
  UI changes: run focused tests, relevant regression checks below, formatting,
  app-wide analysis, and the full current test suite. Add target/visual checks
  where the change affects platform behavior or rendering.

Inspect existing changes and establish relevant baseline failures before editing.
Stop and inspect each nonzero exit code. Distinguish pre-existing failures from
new ones. Never report a check as passed if it failed or did not run.

## Commands and final review
Select commands according to the verification level above. These are examples
from the app root, not a requirement to run all commands on every change:

```powershell
# Focused test example:
.\.tooling\flutter-sdk\bin\flutter.bat test --no-pub test/cubit_test.dart
# Formatting check: replace the example with actual changed Dart paths.
.\.tooling\flutter-sdk\bin\dart.bat format --output=none --set-exit-if-changed lib/app.dart
# App-wide static analysis:
.\.tooling\flutter-sdk\bin\flutter.bat analyze --no-pub
# Full regression suite for broader-impact changes:
.\.tooling\flutter-sdk\bin\flutter.bat test --no-pub
# Final diff whitespace check:
git diff --check
```

Use dart-run-static-analysis for guidance on targeted analysis when appropriate.
Review the final diff, including new untracked files, without staging user work.
Report unrelated formatting differences without reformatting the entire project.
Do not change global Git configuration to resolve sandbox ownership warnings.
If needed, use a command-scoped safe.directory override for the inspected app.
Git diff does not include untracked files; inspect those separately.

## Test selection
- Validation, date handling, normalization, and search:
  test/date_and_search_test.dart and relevant repository tests.
- Cubit loading, saving, retries, and search preservation:
  test/cubit_test.dart.
- SQLite mapping, transactions, constraints, reopen, and migrations:
  test/repository_test.dart.
- Forms, save results, navigation, and unsaved-change handling:
  test/patient_ui_test.dart and relevant date widget tests.

Extend the existing suites when suitable. Add focused files when a separate
behavior merits them. Use flutter test for this Flutter package.

## Patient-data regression checks
For affected behavior, assert:
- All supported patient fields survive create/read/reopen.
- Updates retain identity, file number, and creation timestamp.
- Clearing optional fields persists null after reopening.
- Birth dates retain the calendar day, including leap-day cases.
- Arabic and Persian digits work in validation/search without mutating storage.
- Visits and appointments remain linked to the correct patient.
- Invalid input and missing patients fail without partial writes.
- Concurrent creates produce unique file numbers.
- A failed insert rolls back both the insert and counter allocation.
- Parameterized lookups treat SQL-like input as data.

Use temporary SQLite files with databaseFactoryFfi for persistence tests.
Close databases before cleanup and isolate each test's files.
Use existing repository fakes for UI/Cubit tests; fakes do not prove SQL behavior.

## SQLite migration regression checks
For every schema change:
- Keep a synthetic historical schema fixture independent of current onCreate.
  Do not rely solely on lowering the version of a newly created database.
- Populate representative modified patients, optional values, archived records,
  relationships, and a non-default counter.
- Upgrade through the real LocalDatabase opening path.
- Assert schema version, relevant constraints/indexes, and preserved field values,
  IDs, row counts, relationships, and counter continuity.
- Reopen again to prove upgrades and training seed are not repeated.
- Test fresh creation at the new version and supported multi-step upgrades.
- Exercise a migration failure on a disposable database and inspect the old
  version/data through a raw connection without triggering the upgrade again.
- Assert rollback leaves no partial schema or data changes.
- Run PRAGMA foreign_key_check and PRAGMA integrity_check on test databases.

Do not use a real clinic database as a fixture.
A destructive transformation needs a separate reviewed data-preservation and
recovery plan before implementation.

## Cubit and form regression checks
For affected flows, cover loading, empty, success, failure, and retry.
Use controlled Futures rather than arbitrary delays for pending operations.
Check duplicate-save prevention while saving and after success.
Check failed saves preserve inputs and allow retry.
Check successful saves update list/profile/dashboard behavior as applicable.
Check search preservation, return destination, and unsaved-change warnings.
Close Cubits and dispose test-owned resources.

## Arabic RTL and responsive checks
For UI changes, build tests with Snowy's theme, Arabic localization, and RTL.
Choose sizes relevant to the changed component; major responsive UI changes
should cover the affected breakpoints and both layout modes:
- Narrow phone: 390 logical pixels.
- Editor boundary: 699 and 700 logical pixels.
- Navigation boundary: 849 and 850 logical pixels.
- Wide layout: 1100 logical pixels.

At affected sizes:
- Verify the expected editor/navigation mode and RTL direction.
- Exercise long Arabic names and mixed Arabic/Latin phone/file values.
- Check text scales 1.0 and 2.0.
- Check validation/error text, keyboard insets, scrolling, and reachable actions.
- Fail on unexpected Flutter exceptions and layout overflow.
- Restore viewport, pixel ratio, and other test overrides in teardown.

Widget tests do not establish visual fidelity by themselves.
Inspect changed screens on an available target or through reviewable screenshots.
Add goldens only when a stable rendering environment and reviewed baseline exist;
do not automatically regenerate them to accept a regression.

## Device and build checks
For native dependency, platform, or persistence changes, verify the affected
Windows/Android target when its existing toolchain/device is available.
Check persistence across a full application restart on the tested target.
Use synthetic data in an isolated test installation.

Do not install large toolchains, change system settings, or claim platform
success when the environment prevents the check.
Device integration-test infrastructure is a separate change when needed.

## Security and performance gates

- For changes that affect data, authorization, platform exposure, dependencies or
  distribution, use the relevant [security readiness checks](../../../../SECURITY_RULES.md).
  Record the evidence and any open or owner-approved exception with its scope.
- For rendering, responsiveness or performance changes, use the current
  [reference devices and performance budgets](../../../../docs/engineering/performance.md).
  Keep development measurements and target-device acceptance distinct. Record
  scoped exceptions and review triggers in the
  [technical debt register](../../../../docs/engineering/technical-debt.md).
- For an acceptance decision, use evidence from the checked revision and affected
  scope. Preserve earlier verified results and identify their scope if a
  documentation-only change does not warrant rerunning them.

## Completion report
Include behavior changed, regression tests added, exact commands and results,
pre-existing failures, unverified targets, schema/version changes and migration
coverage where applicable, and any visual review still needed.
Explicitly identify checks not run and why. Documentation/skill validation does
not establish that the application tests pass or that runtime discovery occurred.

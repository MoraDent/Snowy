# Snowy development rules

## Scope and collaboration
- Follow the [workspace AGENTS.md](../../AGENTS.md) and communicate in Egyptian Arabic.
- Snowy is currently a local Flutter application for Windows and Android.
- Preserve existing work, including untracked files. Inspect the diff before editing.
- Keep changes focused. Do not add server, sync, web, authentication, or another
  state-management system unless the task requests it.
- Present major architecture changes and substantial UI changes for review
  before expanding implementation.

## Existing architecture
Maintain this dependency flow:
UI -> feature Cubit -> PatientRepository -> SqlitePatientRepository
-> LocalDatabase -> SQLite.

- Keep dependency composition in lib/app.dart.
- Screens and forms must not access SQLite or perform repository writes directly.
- Keep feature Cubits and their state files in the existing feature structure.
- Keep Patient as the single patient entity. Keep visits and appointments in
  their existing separate domain models.
- Keep display-only derivations in patient_presentation.dart.
- Keep shared validation in PatientInput and existing normalization helpers.
- Keep database opening, schema, seed, and migrations in LocalDatabase.
- Preserve repository injection for tests and resource ownership on disposal.
- Do not reorganize the project or introduce extra layers without a concrete need.

## Dart and state handling
- Follow analysis_options.yaml and format changed Dart code.
- Use sound types; avoid dynamic and forced null assertions where validation or
  type promotion can express the requirement.
- Preserve immutable state and complete Equatable equality.
- Represent loading, empty, success, and error states explicitly where applicable.
- Preserve retry behavior and guard emissions after asynchronous work if closed.
- Prevent repeated saves while saving and after successful completion.
- Keep form input after a failed save and preserve unsaved-change warnings.
- Release controllers, subscriptions, and Cubits according to existing ownership.
- Do not suppress diagnostics or catch errors silently to make checks pass.
- Preserve existing dependencies and lockfile unless the task requires a change.

## Patient data invariants
- Updates preserve id, fileNumber, and createdAt.
- Allocate file numbers and insert patients in the same transaction.
- Preserve unique file numbers, foreign keys, and patient-specific record links.
- Keep optional-field clearing explicit; null must not mean "retain old value"
  when the user intentionally clears a field.
- Store birth dates as calendar dates without timezone conversion.
- Preserve UTC audit timestamps and existing serialization semantics.
- Normalize digits and phone formatting for comparison and validation without
  silently rewriting stored phone values.
- Bind user-supplied SQL values through parameters.
- Do not add hard deletion or change archive behavior without an explicit task.
- Apply [Snowy Security & Privacy Engineering](SECURITY_RULES.md) to patient data and verification artifacts.

## SQLite changes
- Use [LocalDatabase.version](lib/data/local_database.dart) and the ordered migration steps as the source of truth. Read the [migration history](../../05-documentation/Snowy/Architecture.md#الإصدار-والترقية) before any schema change.
- Increment the schema version for schema changes and add ordered upgrade steps.
- Keep existing migration steps compatible with databases already in use.
- Test both fresh creation and upgrades from supported historical versions.
- Keep migrations atomic. Do not nest a separate transaction inside sqflite's
  transactional creation or upgrade callbacks.
- Seed the initial synthetic patient dataset only on fresh creation. Never reseed it on reopen or upgrade. Document migration-specific additions to an already eligible synthetic database and preserve existing data.
- Never recover from an opening or migration failure by deleting the database.
- Do not use destructive downgrade handlers or silently reset schema versions.
- Use isolated temporary databases for tests; never migrate the user's database
  as a development verification step.
- Follow the migration checks in the snowy-dev verification reference.

## Design system and Arabic RTL
- Reuse buildSnowyTheme, SnowyColors, and existing shared widgets.
- Preserve the shared PatientForm for create and edit flows.
- Preserve Arabic locale, localization delegates, and RTL direction.
- Prefer directional padding/alignment for new direction-sensitive layout code.
- Use local LTR direction only for content that requires it, such as phone
  numbers or identifiers, after checking mixed Arabic/Latin rendering.
- Preserve the existing 700px editor and 850px navigation breakpoints unless
  the requested design changes them.
- Check affected layouts for narrow widths, larger text, keyboard visibility,
  long Arabic names, validation messages, and dialog scrolling.
- Do not hide overflow by clipping meaningful content or shrinking all text.
- Review visual changes against the existing design before updating any goldens.

## Verification and delivery
- For Snowy implementation or review work, use snowy-dev when available.
- Follow the [Snowy Engineering & Quality Workflow](.agents/skills/snowy-dev/references/verification.md) for evidence and verification gates.
- Use [Performance Budgets](docs/engineering/performance.md) for device targets and measurement. Record exceptions in the [Technical Debt Register](docs/engineering/technical-debt.md).
- Use the [engineering decision log](docs/engineering/decisions.md) for accepted changes to governance and the current Phase 1 status.
- Documentation-only changes require documentation/link review and skill
  validation when skill files change; no Flutter tests or builds are required.
- Small isolated changes require focused checks plus appropriate static analysis.
- Patient persistence, SQLite migrations, cross-feature state changes, and major
  UI changes require broader regression coverage, including the full test suite.
- Add a reproducing regression test for patient-data, migration, state-flow,
  or layout bugs before fixing them when practical.
- Do not weaken, skip, or delete a failing test to make the change pass.
- Separate pre-existing failures from failures introduced by the task.
- Report changed behavior, exact checks and results, skipped checks, and risks.
- Never claim a check passed unless it actually ran.
- Do not claim device verification, successful builds, or production readiness
  from unit or widget tests alone.

## Toolchain
- Follow the [Snowy toolchain guide](docs/toolchain/README.md) for tool selection,
  scoped use and acceptance evidence. Keep verification proportional to the change.
- Installing new tools or skills requires separate approval.

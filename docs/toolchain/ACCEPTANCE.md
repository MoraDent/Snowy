# Snowy toolchain acceptance

Initial integration on 2026-11-25 (Africa/Cairo). Full acceptance requires installation, discovery, actual invocation, correct output, Snowy integration, security review for the exercised workflow, and repeatability in a new Snowy session. Record the surface for each check. A separate App Server process and a live desktop chat are distinct surfaces.

| Tool | Evidence | Remaining |
| --- | --- | --- |
| Superpowers | Local config enables `superpowers@openai-curated`. The 6.3.0 manifest has an empty hooks object and no MCP declaration. Two fresh Snowy `skills/list` probes omitted the planning, review and verification skills. The catalog advertised the separate `superpowers@openai-curated-remote` 7.0.1 entry as uninstalled and disabled. | Identify the entry available in the desktop plugin picker, then observe actual planning, review and completion verification. No native invocation was verified. |
| Graphify 0.9.119 | Local interpreter and Dart extractor ran with socket and subprocess events blocked for the Python smoke test. The two-, four- and seven-file samples matched 1/1, 3/3 and 8/8 intra-sample relative imports. The project skill passed `quick_validate.py` and appeared as enabled at repository scope in two fresh Codex App Server processes rooted at Snowy. Its single-file command returned the expected import. | Verify actual invocation of the project skill in a fresh Snowy desktop chat. |
| UI/UX Pro Max 2.15.0 | The project skill passed `quick_validate.py` and appeared as enabled at repository scope in the same two Codex App Server processes. The existing Design Studio catalog returned three Flutter layout results and two UX touch/accessibility results from Snowy's root. | Observe native skill invocation and catalog output in a fresh Snowy desktop chat. |
| Dart MCP | Dart plugin tools were exposed in the Design Studio Codex chat. The `roots` tool returned `Success` for Snowy. `analyze_files` returned `No errors` for the six Scheduling files listed below with `applyFixes: false`. SHA-256 matched before and after for all six. | Repeat discovery, registration and analysis in a fresh Snowy Codex App chat. |

## Graphify sample and accuracy

The allowlist began with `scheduling_repository.dart` and `scheduling_cubit.dart`. The data pass added `sqlite_scheduling_repository.dart` and `booking_storage.dart` from Appointments. The UI pass added `scheduling_screen.dart`, `daily_agenda.dart`, and `agenda_toolbar.dart`.

Examples corroborated in source include the Cubit's import of the scheduling contract, the SQLite implementation's import of Booking Storage, and the screen's imports of the Cubit and daily agenda. The extractor emitted an implements candidate for `SqliteSchedulingRepository` and `DoctorSchedulingRepository`, which the source declaration confirms. The real screen-to-Cubit `cubit.execute(command)` and Cubit-to-repository `repository.execute(command)` calls were absent from the regex call output. Import and implements edges alone cannot establish which implementation is injected, which guards pass, or whether a transaction runs.

## Dart source allowlist

`scheduling_repository.dart`, `scheduling_cubit.dart`, `scheduling_screen.dart`, `daily_agenda.dart`, `sqlite_scheduling_repository.dart`, and `agenda_toolbar.dart` under `lib/features/scheduling/`. The check used the MCP tools provided to the Design Studio chat itself. It did not establish discovery in a desktop chat opened at Snowy.

## Desktop verification limits

The Windows automation runtime exited during sandbox setup. The desktop project list contained the parent studio rather than an exact Snowy project root. The App Server proxy closed without initialization, and a separate App Server timed out starting a read-only ephemeral thread. The completed discovery checks used two independent local App Server processes. The Graphify and UI catalog command results were observed separately from native skill invocation.

No application, build, database, or device check was needed for these documentation and registration changes. The project link review and `git diff --check` passed. Existing user edits were preserved.

## Fresh Snowy chat acceptance

1. Open Snowy as the project root in Codex App. In a new local chat inspect the skill picker for Superpowers, Graphify, and UI/UX Pro Max. Record whether each entry is selectable and which skill actually appears in the session evidence.
2. Invoke the Superpowers planning, review, and completion checks using a synthetic exercise. A review should catch a known omission and completion should be supported by a fresh check.
3. Invoke Graphify for the two-file allowlist. Confirm the local extraction emits the Cubit-to-contract import. Invoke UI/UX Pro Max with the generic Flutter responsive-layout prompt and confirm the catalog returns Flutter guidance.
4. Discover Dart MCP in that chat, register Snowy, and run `analyze_files` on `lib/features/scheduling/agenda_strings.dart` and `lib/features/scheduling/scheduling_repository.dart` with `applyFixes: false`. Record the result and compare file hashes. Repeat in a new Snowy chat for persistence.

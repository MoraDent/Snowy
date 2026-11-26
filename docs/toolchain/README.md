# Snowy toolchain

This is the maintained reference for using and accepting tools in the Snowy Flutter repository. The [Design Studio toolchain audit](../../../SnowyDesignStudio/docs/governance/toolchain/TOOLCHAIN_VERIFICATION.md) is dated installation and trial evidence. SnowyDesignStudio owns design governance and [the provisional Balanced / Adaptive review direction](../../../SnowyDesignStudio/docs/governance/design-decision-review-2026-11-20.md). Snowy's [repository rules](../../AGENTS.md) and [verification reference](../../.agents/skills/snowy-dev/references/verification.md) govern implementation and testing.

| Task | Tool and evidence |
| --- | --- |
| Routine documentation or isolated edit | Follow Snowy's proportional verification. Review the diff and run the focused checks warranted by the change. |
| Nontrivial plan, code review, or completion check | Use the matching Superpowers skill when it appears in the active Snowy session. Record the plan, grounded review findings, or fresh check results. |
| Dependency investigation | Use source and Dart tooling for resolved references. Add Graphify for a local structural map when the question spans several files. |
| Flutter diagnostics | Use Dart MCP with an explicit root, narrow file list, and automatic fixes disabled. |
| UI or interaction review | Use UI/UX Pro Max as a local advisory catalog. Apply the current design decision and Flutter constraints for the affected surface. |
| Verified lesson | Update [Lessons learned](LESSONS_LEARNED.md) when the issue and verified prevention are likely to recur. |

## Superpowers

The earlier audit recorded `superpowers@openai-curated` 6.3.0 enabled in the local CLI. In a fresh Snowy chat, select the plugin skill from the picker for the current purpose. Use writing-plans for changes that need a plan, a review skill for an actual review, and verification-before-completion when fresh evidence is needed. A short diff and focused check can cover a routine edit. Keep the current authorization for commits, worktrees, helper servers, delegation, and external data.

For acceptance, use a small synthetic task to ask for a scoped plan, review a supplied draft with a detectable omission, and verify a concrete claim. Require skill invocation evidence and independent output for each stage. Manual reading and plugin cache presence establish separate checks.

## Graphify

Use the existing Graphify 0.9.119 interpreter at `%LOCALAPPDATA%\SnowyToolchain\graphify-0.9.119\Scripts\python.exe`. The project skill uses the Codex repository skill location. Use the reviewed Dart extractor on explicit source files. Keep graphs and raw results private and local. Exclude databases, patient information, credentials, environment files, build output and unrelated documents. Keep hooks, watchers, semantic/cloud passes, and external graph ingestion disabled for this workflow.

A relative import identifies a source dependency. A call candidate needs source or analyzer corroboration for its receiver, target and call site. Behavioral dependencies require tracing injection, guards, asynchronous state and transactions in the source, then proportionate verification where authorized. A graph with missing or ambiguous edges is still useful for navigation.

## UI/UX Pro Max

The Snowy project skill routes to the existing local Design Studio catalog, so the catalog and its scripts have one maintained copy. Use only generic search inputs. Review Flutter-specific suggestions against the provisional Balanced / Adaptive direction and the existing Snowy theme, layout and verification rules. Check Arabic RTL and English LTR, mixed-direction dates and identifiers, keyboard and touch, text scaling and relevant breakpoints. Claims about responsiveness or performance on older devices require separate device evidence.

From Snowy, run the existing catalog offline:

```powershell
py -3.12 -B ../SnowyDesignStudio/.agents/skills/ui-ux-pro-max/scripts/search.py "responsive layout" --stack flutter -n 3
py -3.12 -B ../SnowyDesignStudio/.agents/skills/ui-ux-pro-max/scripts/search.py "touch target size" --domain ux -n 2
```

## Dart MCP

In a Snowy chat use the Dart and Flutter plugin's `roots` tool with `command: add` and `uris: ["file:///D:/Development/Codex_Software_Studio/03-apps/Snowy"]`. Then call `analyze_files` with that root, an explicit source path list, and `applyFixes: false`. Capture the response and compare source hashes before and after. Root registration alone gives no analyzer result. A zero-diagnostic result is scoped to the analyzed files. This workflow needs neither a running app nor DTD.

## Deferred tools

GSD, ECC, Last30Days, Claude-Mem, and OmniRoute are outside this rollout. Revisit Headroom and an external Task Observer after the active tools have verified fresh-session use and a measured workflow need exists.

See [acceptance evidence](ACCEPTANCE.md) for observed results and remaining checks.

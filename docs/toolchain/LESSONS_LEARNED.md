# Lessons learned

Record a lesson when the problem is likely to recur and a prevention step has a demonstrated basis. Keep each entry scoped and link the evidence. Treat an isolated failure as evidence for that run. Proposed changes to AGENTS.md or a skill require review before adoption. Keep patient data, credentials, and private source excerpts out of this log.

## Confirm dependency claims against source

- **Problem.** The Graphify map gave a useful view of Scheduling imports but omitted a call used by the command flow.
- **Root cause.** The Dart extractor in Graphify 0.9.119 uses structural patterns without full Dart type resolution and dispatch analysis.
- **Verified solution.** Compare declared imports with the source and inspect the call site and repository type before deriving the impact of a change.
- **Evidence.** In the seven-file sample, all eight in-sample relative imports matched. Source review identified `SchedulingCubit` calling `repository.execute(command)`, which the extraction omitted. See [acceptance evidence](ACCEPTANCE.md).
- **Prevention.** Record which edges were corroborated and trace injected implementations and guards separately when they matter to the task.
- **Scope.** Local Dart dependency work with the reviewed Graphify release.

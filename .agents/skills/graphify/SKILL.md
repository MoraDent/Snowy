---
name: graphify
description: Map dependencies between explicitly selected Snowy Dart source files using the existing local Graphify extractor. Use for structural dependency investigations spanning several files.
---

# Graphify for Snowy

Read [Snowy's Graphify workflow](../../../docs/toolchain/README.md#graphify). Use the existing versioned interpreter. Resolve the caller-approved Dart files from the Snowy root and pass them individually to the Dart extractor. Keep the input set explicit. Use the following local PowerShell pattern with the requested paths:

```powershell
$graphifyPython = Join-Path $env:LOCALAPPDATA 'SnowyToolchain\graphify-0.9.119\Scripts\python.exe'
& $graphifyPython -B -c 'from pathlib import Path; from graphify.extractors.dart import extract_dart; import sys; result = extract_dart(Path(sys.argv[1]).resolve()); print(*(edge for edge in result["edges"] if edge["relation"] == "imports"), sep=chr(10))' 'lib/features/scheduling/scheduling_cubit.dart'
```

Keep output local and summarize useful relationships without sharing the raw graph. Compare import targets against source and inspect call sites and injection separately. Use source or Dart tooling to resolve uncertainty. The repository skill provides the Codex entry point for the existing tool. If the versioned interpreter is missing, report that condition and refer to Snowy's toolchain guide.

# The data manifest tool

`manifest.py` reads, checks, writes and merges data manifests of format 1. The format is specified in the document "Data manifest format" (`Docs/Icu4Swift/Data manifest format.pdf`). Every tool that makes or uses a manifest should go through this file, so that there is one implementation of the rules.

```
python3 -I -B manifest.py check <file>...                says if each file is a valid manifest
python3 -I -B manifest.py show  <file>                   prints what the manifest ships
python3 -I -B manifest.py merge <file>... --out <file>   merges manifests
python3 -I -B manifest.py write <file> --out <file>      writes the file again in the one written form
python3 -I -B test_manifest.py                           runs the tests (12,025 checks)
```

As a module it gives `load`, `loads`, `dump`, `save`, `new`, `add`, `effective_locales`, `merge` and `ManifestError`.

The tool is Python, as the tools of the experiments. It uses only the standard library.

Experiment 05 (`experiments/05-one-manifest`) uses it for both ICU4C and Swift.

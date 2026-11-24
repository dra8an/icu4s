# ``Collation``

The order of strings in a language: compare, sort keys (the engine of the user's collation branch, ICU4C's data). An app that does not sort Han text can take ICU4C's smaller root, 400 KB less: `{"keys": {"collation-root": ["implicithan"]}}` in `icu-data.json` (Han in code point order, as ICU4X's default).

## Overview

A module of icu4s, a modular ICU in Swift: an app links only the modules it imports, and the data tool gives it only the data its code names (see the README of the package). The decisions behind the module are in DECISIONS.md.

#!/bin/bash
# Builds the ICU4X oracle (Verification/oracle-icu4x, overnight T28) into work/icu4x-oracle/: Cargo's home and the build
# in work/ (nothing is written to ~/.cargo or to the clone of ICU4X); the first build reads ICU4X's dependencies from
# crates.io. Prints the path of the program.
set -e
cd "$(dirname "$0")/.."
ROOT=$(pwd)
export CARGO_HOME=$ROOT/work/cargo-home
export PATH=$HOME/.cargo/bin:$PATH
cargo build --release --quiet --manifest-path Verification/oracle-icu4x/Cargo.toml --target-dir $ROOT/work/icu4x-oracle 1>&2
echo $ROOT/work/icu4x-oracle/release/icu4x-oracle

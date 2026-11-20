#!/bin/bash
# Only the tests of number formatting (the modules Numbers, CompactNumbers, Currencies, NumberSkeletons, NumberRanges,
# RuleNumbers): seconds, not the minutes of the whole suite. Run it after a change of the number code.
cd "$(dirname "$0")/.."
SUITES="CompactDecimalFormatTests|CompactNotationTests|CurrencyFormatTests|DecimalFormatAPITests|DecimalFormatDataDrivenTests|DecimalNumberTests|FormatterGoldenTests|NumberDataDrivenTests|NumberFormatCnumTests|NumberFormatCTests|NumberFormatFormatHalfTests|NumberFormatMoreTests|NumberFormatSpecificationTests|NumberFormatterApiOtherTests|NumberFormatterApiTests|NumberFormatterApiUnitTests|NumberFormatterCTests|NumberFormatTests|NumberPartsTests|NumberPermutationTests|NumberRangeAndCurrencyCTests|NumberRangeGoldenTests|NumberRangeTests|NumberRegressionTests|NumberSkeletonTests|NumberStyleTests|NumberTooLargeTests|RuleNumbersTests|SmallReaderTests"
swift test --filter "$SUITES" 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E "error|✘ Test.*(recorded)|Test run with|Fatal|^↳   .* → "

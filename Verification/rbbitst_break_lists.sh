#!/bin/bash
# ICU4C's en boundaries of the fixed texts of rbbitst.cpp's TestWordBreaks, TestLineBreaks and TestSentBreaks. ICU4C's
# tests compare its break iterators with the test's own reference implementations (the monkeys) on these texts; this
# takes the texts (strlist) out of the test file, compiles them against ICU4C and writes ICU4C's boundaries, which agree
# with the monkeys when ICU4C's tests pass. One row per text: test, the text's UTF-16 code units in hexadecimal, the
# boundaries (UTF-16 offsets).
# Usage: Verification/rbbitst_break_lists.sh > Tests/Golden/rbbitst-break-lists.tsv
set -e
cd "$(dirname "$0")/.."
SRC=experiments/02-icu4c-manifest/work/src/icu4c/source
ICU=experiments/02-icu4c-manifest/work/icu-full
F=$SRC/test/intltest/rbbitst.cpp
W=$(mktemp -d /tmp/icu4s-rbbitst.XXXXXX)
# The strlist of a test function: from "static const char *strlist[] =" to the first "};" after it.
strlist() {
    local start=$(grep -n "::$1()" $F | head -1 | cut -d: -f1)
    local first=$(awk -v s=$start 'NR>s && /static const char \*strlist\[\] =/{print NR; exit}' $F)
    local last=$(awk -v s=$first 'NR>s && /^ *};/{print NR; exit}' $F)
    echo "static const char *$2[] ="
    sed -n "$((first + 1)),${last}p" $F
}
{
    echo '#include <stdio.h>'
    echo '#include "unicode/brkiter.h"'
    echo '#include "unicode/ustring.h"'
    echo 'using namespace icu;'
    strlist TestWordBreaks words
    strlist TestLineBreaks lines
    strlist TestSentBreaks sentences
    cat <<'CPP'
static void run(const char *name, const char *const *list, size_t count, BreakIterator *bi) {
    for (size_t i = 0; i < count; ++i) {
        char16_t text[400];
        int32_t length = u_unescape(list[i], text, 400);
        UnicodeString s(text, length);
        bi->setText(s);
        printf("rbbitst.cpp:%s\t", name);
        for (int32_t k = 0; k < length; ++k) printf(k ? " %04X" : "%04X", text[k]);
        printf("\t");
        for (int32_t b = bi->first(), k = 0; b != BreakIterator::DONE; b = bi->next(), ++k) printf(k ? " %d" : "%d", b);
        printf("\n");
    }
}
int main() {
    UErrorCode status = U_ZERO_ERROR;
    Locale en("en");
    BreakIterator *word = BreakIterator::createWordInstance(en, status);
    BreakIterator *line = BreakIterator::createLineInstance(en, status);
    BreakIterator *sentence = BreakIterator::createSentenceInstance(en, status);
    if (U_FAILURE(status)) { fprintf(stderr, "%s\n", u_errorName(status)); return 1; }
    run("TestWordBreaks", words, sizeof(words) / sizeof(words[0]), word);
    run("TestLineBreaks", lines, sizeof(lines) / sizeof(lines[0]), line);
    run("TestSentBreaks", sentences, sizeof(sentences) / sizeof(sentences[0]), sentence);
    delete word; delete line; delete sentence;
    return 0;
}
CPP
} > $W/breaks.cpp
c++ -std=c++17 -I$ICU/include -L$ICU/lib -licuuc -licudata -o $W/breaks $W/breaks.cpp
echo "# rbbitst.cpp TestWordBreaks, TestLineBreaks, TestSentBreaks: ICU4C's en boundaries of their texts (Verification/rbbitst_break_lists.sh)"
DYLD_LIBRARY_PATH=$ICU/lib $W/breaks
rm -rf $W

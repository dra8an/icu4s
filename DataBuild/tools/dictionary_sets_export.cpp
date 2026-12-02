// The character sets of ICU4C 80's dictionary break engines (common/dictbe.cpp: ThaiBreakEngine, LaoBreakEngine,
// BurmeseBreakEngine, KhmerBreakEngine constructors), made with the same patterns and changes as there, for the data
// build (DataBuild/kind_segmentation_dictionaries.py). One line per set: "<script> <set> <first>-<last> ...", in hex.
// Overnight T6, decision 204.
#include <stdio.h>
#include <unicode/uniset.h>
#include <unicode/unistr.h>
using namespace icu;

static void print(const char *script, const char *name, const UnicodeSet &set) {
    printf("%s %s", script, name);
    for (int32_t i = 0; i < set.getRangeCount(); i++) printf(" %X-%X", set.getRangeStart(i), set.getRangeEnd(i));
    printf("\n");
}

int main() {
    UErrorCode status = U_ZERO_ERROR;
    {   // ThaiBreakEngine
        UnicodeSet word(UnicodeString(u"[[:Thai:]&[:LineBreak=SA:]]"), status), mark(UnicodeString(u"[[:Thai:]&[:LineBreak=SA:]&[:M:]]"), status);
        mark.add(0x0020);
        UnicodeSet end = word; end.remove(0x0E31); end.remove(0x0E40, 0x0E44);
        UnicodeSet begin; begin.add(0x0E01, 0x0E2E); begin.add(0x0E40, 0x0E44);
        print("thai", "word", word); print("thai", "mark", mark); print("thai", "end", end); print("thai", "begin", begin);
    }
    {   // LaoBreakEngine
        UnicodeSet word(UnicodeString(u"[[:Laoo:]&[:LineBreak=SA:]]"), status), mark(UnicodeString(u"[[:Laoo:]&[:LineBreak=SA:]&[:M:]]"), status);
        mark.add(0x0020);
        UnicodeSet end = word; end.remove(0x0EC0, 0x0EC4);
        UnicodeSet begin; begin.add(0x0E81, 0x0EAE); begin.add(0x0EDC, 0x0EDD); begin.add(0x0EC0, 0x0EC4);
        print("lao", "word", word); print("lao", "mark", mark); print("lao", "end", end); print("lao", "begin", begin);
    }
    {   // BurmeseBreakEngine
        UnicodeSet word(UnicodeString(u"[[:Mymr:]&[:LineBreak=SA:]]"), status), mark(UnicodeString(u"[[:Mymr:]&[:LineBreak=SA:]&[:M:]]"), status);
        mark.add(0x0020);
        UnicodeSet begin; begin.add(0x1000, 0x102A);
        UnicodeSet end(UnicodeString(u"[[:Mymr:]&[:LineBreak=SA:]]"), status);
        print("burmese", "word", word); print("burmese", "mark", mark); print("burmese", "end", end); print("burmese", "begin", begin);
    }
    {   // KhmerBreakEngine
        UnicodeSet word(UnicodeString(u"[[:Khmr:]&[:LineBreak=SA:]]"), status), mark(UnicodeString(u"[[:Khmr:]&[:LineBreak=SA:]&[:M:]]"), status);
        mark.add(0x0020);
        UnicodeSet end = word; end.remove(0x17D2);
        UnicodeSet begin; begin.add(0x1780, 0x17B3);
        print("khmer", "word", word); print("khmer", "mark", mark); print("khmer", "end", end); print("khmer", "begin", begin);
    }
    {   // CjkBreakEngine, Chinese and Japanese: the characters of the run; no marks, ends or begins.
        UnicodeSet word(UnicodeString(u"[[:Han:][:Hiragana:][:Katakana:]\\u30fc\\uff70\\uff9e\\uff9f]"), status), none;
        print("cj", "word", word); print("cj", "mark", none); print("cj", "end", none); print("cj", "begin", none);
    }
    return U_FAILURE(status) ? 1 : 0;
}

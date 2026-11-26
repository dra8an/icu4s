// Prints what ICU4C's transliterators give, in the same form as "icu4s-verify translit":
//   icu_translit ids                         the identifiers of Transliterator::getAvailableIDs, sorted
//   icu_translit <ids> <texts> [reverse]     for each identifier and each text: "<id>\t<n>\t<result>" (tab and newline
//                                            escaped), or "<id>\t<n>\tU_INVALID_ID" when it cannot be made
//   icu_translit rules <rules> <texts>       each line of <rules> a rule set (Transliterator::createFromRules): for
//                                            each text "<line>\t<n>\t<result>", or "<line>\t0\tERROR" when the rules
//                                            do not parse (Verification/translit_rule_monkey.py)
// The texts are lines (not "#") with ICU4C's escapes (UnicodeString::unescape).

#include <cstdio>
#include <fstream>
#include <set>
#include <string>
#include <vector>
#include "unicode/translit.h"
#include "unicode/strenum.h"
using namespace icu;

int main(int argc, char **argv) {
    if (argc == 2) {
        UErrorCode status = U_ZERO_ERROR;
        StringEnumeration *ids = Transliterator::getAvailableIDs(status);
        std::set<std::string> sorted;
        const UnicodeString *id;
        while ((id = ids->snext(status)) != nullptr) { std::string s; id->toUTF8String(s); sorted.insert(s); }
        delete ids;
        for (auto &s : sorted) printf("%s\n", s.c_str());
        return 0;
    }
    if (argc == 4 && std::string(argv[1]) == "rules") {
        std::vector<std::string> rules, texts;
        std::ifstream a(argv[2]), b(argv[3]);
        for (std::string l; std::getline(a, l);) rules.push_back(l);
        for (std::string l; std::getline(b, l);) if (!l.empty() && l[0] != '#') texts.push_back(l);
        for (size_t r = 0; r < rules.size(); r++) {
            UErrorCode status = U_ZERO_ERROR;
            UParseError pe;
            Transliterator *t = Transliterator::createFromRules(UNICODE_STRING_SIMPLE("x"), UnicodeString::fromUTF8(rules[r]), UTRANS_FORWARD, pe, status);
            if (U_FAILURE(status) || t == nullptr) { printf("%zu\t0\tERROR\n", r + 1); delete t; continue; }
            for (size_t i = 0; i < texts.size(); i++) {
                UnicodeString s = UnicodeString::fromUTF8(texts[i]).unescape();
                t->transliterate(s);
                std::string o, e;
                s.toUTF8String(o);
                for (char c : o) { if (c == '\t') e += "\\t"; else if (c == '\n') e += "\\n"; else e += c; }
                // fwrite, not %s: a text can hold U+0000 (the rule "a > \0;"), which %s would cut.
                printf("%zu\t%zu\t", r + 1, i + 1);
                fwrite(e.data(), 1, e.size(), stdout);
                printf("\n");
            }
            delete t;
        }
        return 0;
    }
    std::vector<std::string> ids, texts;
    std::ifstream a(argv[1]), b(argv[2]);
    for (std::string l; std::getline(a, l);) if (!l.empty()) ids.push_back(l);
    for (std::string l; std::getline(b, l);) if (!l.empty() && l[0] != '#') texts.push_back(l);
    for (auto &id : ids) {
        UErrorCode status = U_ZERO_ERROR;
        UParseError pe;
        Transliterator *t = Transliterator::createInstance(UnicodeString::fromUTF8(id), argc > 3 ? UTRANS_REVERSE : UTRANS_FORWARD, pe, status);
        if (U_FAILURE(status)) {
            for (size_t i = 0; i < texts.size(); i++) printf("%s\t%zu\tU_INVALID_ID\n", id.c_str(), i + 1);
            continue;
        }
        for (size_t i = 0; i < texts.size(); i++) {
            UnicodeString s = UnicodeString::fromUTF8(texts[i]).unescape();
            t->transliterate(s);
            std::string o, e;
            s.toUTF8String(o);
            for (char c : o) { if (c == '\t') e += "\\t"; else if (c == '\n') e += "\\n"; else e += c; }
            printf("%s\t%zu\t", id.c_str(), i + 1);
            fwrite(e.data(), 1, e.size(), stdout);
            printf("\n");
        }
        delete t;
    }
    return 0;
}

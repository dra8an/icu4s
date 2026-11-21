// Exports ICU4C's transliteration data for DataBuild/kind_transliteration.py (decision 142), as JSON lines:
//   {"id": ..., "type": "file"|"internal"|"alias", "direction": "F"|"R", "text": <rules or alias>}  the registry of root
//       (RuleBasedTransliteratorIDs), with the rules as ICU4C's data has them (genrb's process(transliterator) strips them)
//   {"any": "Any-Latin/BGN", "target": ..., "variant": ..., "script": <UScriptCode>}  ICU4C's AnyTransliterators
//   {"bundle": "el", "key": "TransliterateLATIN", "items": [...]}  the locale bundles of the transliterators
//   {"available": [...]}  Transliterator::getAvailableIDs
// Build: clang++ -std=c++17 -I<icu>/include -I<icu4c source>/common -L<icu>/lib -licui18n -licuuc -licudata

#include <cstdio>
#include <set>
#include <string>
#include "unicode/translit.h"
#include "unicode/strenum.h"
#include "unicode/ures.h"
#include "unicode/uscript.h"
#include "unicode/ustring.h"
#include "uresimp.h"
#include "unicode/udata.h"
#ifndef U_ICUDATA_TRANSLIT
#define U_ICUDATA_TRANSLIT U_ICUDATA_NAME U_TREE_SEPARATOR_STRING "translit"
#endif
using namespace icu;

static std::string json(const UnicodeString &s) {
    std::string out = "\"";
    for (int32_t i = 0; i < s.length(); i++) {
        UChar c = s.charAt(i);
        char buf[8];
        if (c == '"' || c == '\\') { out += '\\'; out += (char)c; }
        else if (c < 0x20 || (c >= 0x7F && c < 0xA0) || U16_IS_SURROGATE(c)) { snprintf(buf, sizeof buf, "\\u%04X", c); out += buf; }
        else { std::string u; UnicodeString(c).toUTF8String(u); out += u; }
    }
    return out + "\"";
}

int main() {
    UErrorCode status = U_ZERO_ERROR;
    UResourceBundle *bundle = ures_openDirect(U_ICUDATA_TRANSLIT, "root", &status);
    UResourceBundle *ids = ures_getByKey(bundle, "RuleBasedTransliteratorIDs", nullptr, &status);
    if (U_FAILURE(status)) { fprintf(stderr, "%s\n", u_errorName(status)); return 1; }
    for (int32_t i = 0; i < ures_getSize(ids); i++) {
        UErrorCode s = U_ZERO_ERROR;
        UResourceBundle *row = ures_getByIndex(ids, i, nullptr, &s);
        UResourceBundle *res = ures_getNextResource(row, nullptr, &s);
        std::string key = ures_getKey(res);
        int32_t length = 0;
        if (key == "alias") {
            const UChar *text = ures_getString(res, &length, &s);
            printf("{\"id\": %s, \"type\": \"alias\", \"direction\": \"F\", \"text\": %s}\n", json(UnicodeString(ures_getKey(row), -1, US_INV)).c_str(), json(UnicodeString(text, length)).c_str());
        } else {
            const UChar *text = ures_getStringByKey(res, "resource", &length, &s);
            int32_t dl = 0;
            const UChar *direction = ures_getStringByKey(res, "direction", &dl, &s);
            printf("{\"id\": %s, \"type\": \"%s\", \"direction\": \"%c\", \"text\": %s}\n", json(UnicodeString(ures_getKey(row), -1, US_INV)).c_str(), key.c_str(), (char)direction[0], json(UnicodeString(text, length)).c_str());
        }
        if (U_FAILURE(s)) { fprintf(stderr, "%s: %s\n", ures_getKey(row), u_errorName(s)); return 1; }
        ures_close(res);
        ures_close(row);
    }
    // The locale bundles (el.txt): every Transliterate* resource of every bundle but root.
    for (const char *name : {"el"}) {
        UErrorCode s = U_ZERO_ERROR;
        UResourceBundle *b = ures_openDirect(U_ICUDATA_TRANSLIT, name, &s);
        for (int32_t i = 0; U_SUCCESS(s) && i < ures_getSize(b); i++) {
            UResourceBundle *r = ures_getByIndex(b, i, nullptr, &s);
            printf("{\"bundle\": \"%s\", \"key\": \"%s\", \"items\": [", name, ures_getKey(r));
            for (int32_t j = 0; j < ures_getSize(r); j++) {
                int32_t length = 0;
                const UChar *text = ures_getStringByIndex(r, j, &length, &s);
                printf("%s%s", j ? ", " : "", json(UnicodeString(text, length)).c_str());
            }
            printf("]}\n");
            ures_close(r);
        }
        ures_close(b);
    }
    StringEnumeration *available = Transliterator::getAvailableIDs(status);
    std::set<std::string> all;
    const UnicodeString *id;
    while ((id = available->snext(status)) != nullptr) { std::string u; id->toUTF8String(u); all.insert(u); }
    delete available;
    printf("{\"available\": [");
    bool first = true;
    for (auto &u : all) { printf("%s\"%s\"", first ? "" : ", ", u.c_str()); first = false; }
    printf("]}\n");
    // The AnyTransliterators: the available IDs "Any-<target>[/<variant>]" whose target names a script.
    const std::set<std::string> builtins = {"Null", "Lower", "Upper", "Title", "Name", "Remove", "Hex", "NFC", "NFD", "NFKC", "NFKD", "FCD", "FCC", "BreakInternal"};
    for (auto &u : all) {
        if (u.rfind("Any-", 0) != 0) continue;
        std::string rest = u.substr(4), target = rest, variant;
        size_t slash = rest.find('/');
        if (slash != std::string::npos) { target = rest.substr(0, slash); variant = rest.substr(slash + 1); }
        if (builtins.count(target)) continue;
        UScriptCode code[10];
        UErrorCode s = U_ZERO_ERROR;
        int32_t n = uscript_getCode(target.c_str(), code, 10, &s);
        if (U_FAILURE(s) || n < 1) continue;
        printf("{\"any\": \"%s\", \"target\": \"%s\", \"variant\": \"%s\", \"script\": %d}\n", u.c_str(), target.c_str(), variant.c_str(), (int)code[0]);
    }
    ures_close(ids);
    ures_close(bundle);
    return 0;
}

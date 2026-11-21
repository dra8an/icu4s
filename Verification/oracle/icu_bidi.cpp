// Prints what ICU4C's ubidi gives for texts, in the same form as "icu4s-verify bidi": for each text (one on each line of
// standard input, as hexadecimal code points) and each paragraph direction (ltr: 0, rtl: 1, auto: UBIDI_DEFAULT_LTR),
// the paragraphs (start-end:level, in code points), the levels of the code points (ubidi_getLevels of the paragraph
// object, with L1 at the end of each paragraph; "x" for the characters that rule X9 removes), and the visual order of each paragraph as a line (ubidi_setLine,
// ubidi_getVisualMap; without the removed characters).

#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

#include "unicode/ubidi.h"
#include "unicode/uchar.h"
#include "unicode/utf16.h"

static bool removed(UChar32 c) {
    switch (u_charDirection(c)) {
    case U_BOUNDARY_NEUTRAL: case U_LEFT_TO_RIGHT_EMBEDDING: case U_RIGHT_TO_LEFT_EMBEDDING:
    case U_LEFT_TO_RIGHT_OVERRIDE: case U_RIGHT_TO_LEFT_OVERRIDE: case U_POP_DIRECTIONAL_FORMAT: return true;
    default: return false;
    }
}

int main() {
    static char line[8192];
    int number = 0;
    UBiDi *bidi = ubidi_open();
    UBiDi *lineBidi = ubidi_open();
    while (fgets(line, sizeof(line), stdin) != nullptr) {
        number++;
        std::vector<UChar32> cps;
        for (char *p = strtok(line, " \n"); p; p = strtok(nullptr, " \n")) { cps.push_back((UChar32)strtol(p, nullptr, 16)); }
        std::vector<UChar> units;
        std::vector<int> cpOfUnit;
        for (size_t i = 0; i < cps.size(); i++) {
            UChar buffer[2]; int32_t n = 0; UBool error = false;
            U16_APPEND(buffer, n, 2, cps[i], error);
            for (int32_t k = 0; k < n; k++) { units.push_back(buffer[k]); cpOfUnit.push_back((int)i); }
        }
        const char *names[] = {"ltr", "rtl", "auto"};
        UBiDiLevel levels[] = {0, 1, UBIDI_DEFAULT_LTR};
        for (int d = 0; d < 3; d++) {
            UErrorCode status = U_ZERO_ERROR;
            ubidi_setPara(bidi, units.data(), (int32_t)units.size(), levels[d], nullptr, &status);
            std::string paragraphs, levelText, order;
            int32_t count = ubidi_countParagraphs(bidi);
            for (int32_t p = 0; p < count; p++) {
                int32_t start = 0, limit = 0; UBiDiLevel level = 0;
                ubidi_getParagraphByIndex(bidi, p, &start, &limit, &level, &status);
                char b[64];
                snprintf(b, sizeof(b), "%s%d-%d:%d", p ? "," : "", cpOfUnit[start], limit < (int32_t)units.size() ? cpOfUnit[limit] : (int)cps.size(), level);
                paragraphs += b;
                ubidi_setLine(bidi, start, limit, lineBidi, &status);
                // The levels of the paragraph object (L1 is applied at the end of each paragraph): a line object whose
                // levels are all even says UBIDI_LTR and gives the paragraph level for all (an Arabic digit at level 2
                // in a left-to-right line shows as 0); its order is the same.
                const UBiDiLevel *paragraphLevels = ubidi_getLevels(bidi, &status);
                for (int32_t u = start; u < limit; u++) {
                    if (u > start && cpOfUnit[u] == cpOfUnit[u - 1]) { continue; }
                    if (!levelText.empty()) { levelText += " "; }
                    levelText += removed(cps[cpOfUnit[u]]) ? std::string("x") : std::to_string(paragraphLevels[u]);
                }
                std::vector<int32_t> map(limit - start);
                ubidi_getVisualMap(lineBidi, map.data(), &status);
                int last = -1;
                for (int32_t v = 0; v < limit - start; v++) {
                    int cp = cpOfUnit[start + map[v]];
                    if (cp == last || removed(cps[cp])) { last = cp; continue; }
                    last = cp;
                    if (!order.empty()) { order += " "; }
                    order += std::to_string(cp);
                }
            }
            printf("%d\t%s\t%s\t%s\t%s\n", number, names[d], U_SUCCESS(status) ? paragraphs.c_str() : u_errorName(status), levelText.c_str(), order.c_str());
        }
    }
    ubidi_close(lineBidi);
    ubidi_close(bidi);
    return 0;
}

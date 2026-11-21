/*
 * The data of UTS #46 (IDNA) of ICU4C for the data build (DataBuild/kind_idna.py), from ICU4C's own API. Decision 134.
 * For each code point that has something: "<code point>\t<mapping>\t<properties>", in hexadecimal:
 *   mapping     the decomposition of ICU4C's "uts46" Normalizer2 (unorm2_getDecomposition): code points separated by
 *               spaces; "-" when there is none or when it is the canonical decomposition (NFD), which the NFC after
 *               the mapping does anyway; "" (empty) when the code point is removed (ignored by UTS #46).
 *               Disallowed code points map to U+FFFD.
 *   properties  bits 0-4 the bidi class (u_charDirection), 5-7 the joining type, 8 a mark (general category M),
 *               9 a virama (combining class 9 of the uts46 normalizer), 10-11 the script: 1 Greek, 2 Hebrew,
 *               3 Hiragana, Katakana or Han (for the checks of CONTEXTJ, CONTEXTO and the BiDi rule).
 */
#include <stdio.h>
#include "unicode/unorm2.h"
#include "unicode/uchar.h"
#include "unicode/uscript.h"
#include "unicode/utf16.h"

int main(void) {
    UErrorCode status = U_ZERO_ERROR;
    const UNormalizer2 *uts46 = unorm2_getInstance(NULL, "uts46", UNORM2_COMPOSE, &status);
    const UNormalizer2 *nfd = unorm2_getNFDInstance(&status);
    if (U_FAILURE(status)) { fprintf(stderr, "uts46: %s\n", u_errorName(status)); return 1; }
    for (UChar32 c = 0; c <= 0x10FFFF; c++) {
        UChar buffer[64];
        UErrorCode s = U_ZERO_ERROR;
        int32_t length = unorm2_getDecomposition(uts46, c, buffer, 64, &s);
        UChar canonical[64];
        int32_t canonicalLength = unorm2_getDecomposition(nfd, c, canonical, 64, &s);
        if (length >= 0 && length == canonicalLength) {
            int same = 1;
            for (int32_t k = 0; k < length; k++) { if (buffer[k] != canonical[k]) { same = 0; } }
            if (same) { length = -1; }
        }
        UErrorCode e = U_ZERO_ERROR;
        UScriptCode script = uscript_getScript(c, &e);
        int group = script == USCRIPT_GREEK ? 1 : script == USCRIPT_HEBREW ? 2 :
                    (script == USCRIPT_HIRAGANA || script == USCRIPT_KATAKANA || script == USCRIPT_HAN) ? 3 : 0;
        int properties = u_charDirection(c) | u_getIntPropertyValue(c, UCHAR_JOINING_TYPE) << 5 |
                         ((U_GET_GC_MASK(c) & U_GC_M_MASK) != 0) << 8 | (unorm2_getCombiningClass(uts46, c) == 9) << 9 | group << 10;
        if (length < 0 && properties == 0) { continue; }
        printf("%X\t", c);
        if (length < 0) {
            printf("-");
        } else {
            for (int32_t k = 0; k < length;) { UChar32 d; U16_NEXT(buffer, k, length, d); printf("%s%X", k > U16_LENGTH(d) ? " " : "", d); }
        }
        printf("\t%X\n", properties);
    }
    return 0;
}

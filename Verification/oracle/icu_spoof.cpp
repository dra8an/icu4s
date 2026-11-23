// Prints what ICU4C's spoof checker (uspoof_open, its default settings) gives, in the same form as "icu4s-verify spoof":
// for an identifier (hexadecimal code points on a line of standard input), "<number>\tcheck\t<checks> <restriction
// level> <zero digits>" (uspoof_check2 with a USpoofCheckResult) and "<number>\tskeleton\t<code points>"; for a pair
// "id1/id2", "<number>\tconfusable\t<uspoof_areConfusable>". With the bidi skeletons (decision 154): for an identifier
// "<number>\tbidiskeleton <L|R>\t<code points>" (uspoof_getBidiSkeleton, UBIDI_LTR and UBIDI_RTL), for a pair
// "<number>\tbidiconfusable <L|R>\t<uspoof_areBidiConfusable>".

#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <string>
#include <vector>

#include "unicode/uspoof.h"
#include "unicode/uset.h"
#include "unicode/utf16.h"

static std::vector<UChar> parse(char *text) {
    std::vector<UChar> out;
    for (char *p = strtok(text, " "); p; p = strtok(nullptr, " ")) {
        UChar32 c = (UChar32)strtol(p, nullptr, 16);
        UChar b[2]; int32_t n = 0; UBool e = false; U16_APPEND(b, n, 2, c, e);
        out.insert(out.end(), b, b + n);
    }
    return out;
}

int main() {
    UErrorCode status = U_ZERO_ERROR;
    USpoofChecker *sc = uspoof_open(&status);
    USpoofCheckResult *result = uspoof_openCheckResult(&status);
    static char line[8192];
    int number = 0;
    while (fgets(line, sizeof(line), stdin) != nullptr) {
        number++;
        line[strcspn(line, "\n")] = 0;
        char *slash = strchr(line, '/');
        if (slash != nullptr) {
            *slash = 0;
            std::vector<UChar> a = parse(line), b = parse(slash + 1);
            UErrorCode s = U_ZERO_ERROR;
            int32_t r = uspoof_areConfusable(sc, a.data(), (int32_t)a.size(), b.data(), (int32_t)b.size(), &s);
            printf("%d\tconfusable\t%X\n", number, U_SUCCESS(s) ? r : -1);
            for (int d = 0; d < 2; d++) {
                UErrorCode t = U_ZERO_ERROR;
                int32_t q = uspoof_areBidiConfusable(sc, d ? UBIDI_RTL : UBIDI_LTR, a.data(), (int32_t)a.size(), b.data(), (int32_t)b.size(), &t);
                printf("%d\tbidiconfusable %c\t%X\n", number, d ? 'R' : 'L', U_SUCCESS(t) ? q : -1);
            }
            continue;
        }
        std::vector<UChar> id = parse(line);
        UErrorCode s = U_ZERO_ERROR;
        int32_t checks = uspoof_check2(sc, id.data(), (int32_t)id.size(), result, &s);
        URestrictionLevel level = uspoof_getCheckResultRestrictionLevel(result, &s);
        const USet *numerics = uspoof_getCheckResultNumerics(result, &s);
        std::string zeros;
        char b[32];
        for (int32_t i = 0; i < uset_getItemCount(numerics); i++) {
            UChar32 start, end;
            uset_getItem(numerics, i, &start, &end, nullptr, 0, &s);
            for (UChar32 c = start; c <= end; c++) { snprintf(b, sizeof(b), "%s%X", zeros.empty() ? "" : ",", c); zeros += b; }
        }
        printf("%d\tcheck\t%X %X %s\n", number, checks & 0xFFFF, (unsigned)level, zeros.c_str());
        UChar skeleton[1024];
        int32_t n = uspoof_getSkeleton(sc, 0, id.data(), (int32_t)id.size(), skeleton, 1024, &s);
        std::string out;
        for (int32_t k = 0; k < n;) { UChar32 c; U16_NEXT(skeleton, k, n, c); snprintf(b, sizeof(b), "%s%X", out.empty() ? "" : " ", c); out += b; }
        printf("%d\tskeleton\t%s\n", number, out.c_str());
        for (int d = 0; d < 2; d++) {
            UErrorCode t = U_ZERO_ERROR;
            int32_t m = uspoof_getBidiSkeleton(sc, d ? UBIDI_RTL : UBIDI_LTR, id.data(), (int32_t)id.size(), skeleton, 1024, &t);
            std::string bidi;
            for (int32_t k = 0; U_SUCCESS(t) && k < m;) { UChar32 c; U16_NEXT(skeleton, k, m, c); snprintf(b, sizeof(b), "%s%X", bidi.empty() ? "" : " ", c); bidi += b; }
            printf("%d\tbidiskeleton %c\t%s\n", number, d ? 'R' : 'L', U_SUCCESS(t) ? bidi.c_str() : "error");
        }
    }
    uspoof_closeCheckResult(result);
    uspoof_close(sc);
    return 0;
}

// Prints what ICU4C's UTS #46 gives, in the same form as "icu4s-verify idna": for each input (hexadecimal code points on
// each line of standard input), each set of options (0x30 ICU4C's default, 0 transitional, 0x7E and 0x4E with every
// check, 0x3C icu4s's default: CheckBidi, CheckJoiners, nontransitional) and each function (nameToASCII, nameToUnicode, labelToASCII, labelToUnicode): "<number>\t<options>\t<function>\t
// <result as hexadecimal UTF-16 code units> <errors in hexadecimal> <isTransitionalDifferent>".

#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <string>
#include <vector>

#include "unicode/uidna.h"
#include "unicode/utf16.h"

int main() {
    const uint32_t optionSets[] = {0x30, 0, 0x7E, 0x4E, 0x3C};
    const int sets = sizeof(optionSets) / sizeof(optionSets[0]);
    UIDNA *idna[sizeof(optionSets) / sizeof(optionSets[0])];
    for (int o = 0; o < sets; o++) { UErrorCode status = U_ZERO_ERROR; idna[o] = uidna_openUTS46(optionSets[o], &status); }
    static char line[16384];
    int number = 0;
    while (fgets(line, sizeof(line), stdin) != nullptr) {
        number++;
        std::vector<UChar> src;
        for (char *p = strtok(line, " \n"); p; p = strtok(nullptr, " \n")) {
            UChar32 c = (UChar32)strtol(p, nullptr, 16);
            UChar b[2]; int32_t n = 0; UBool e = false; U16_APPEND(b, n, 2, c, e);
            src.insert(src.end(), b, b + n);
        }
        const char *names[] = {"nameToASCII", "nameToUnicode", "labelToASCII", "labelToUnicode"};
        for (int o = 0; o < sets; o++) {
            for (int f = 0; f < 4; f++) {
                UChar dest[4096];
                UIDNAInfo info = UIDNA_INFO_INITIALIZER;
                UErrorCode status = U_ZERO_ERROR;
                int32_t length;
                switch (f) {
                case 0: length = uidna_nameToASCII(idna[o], src.data(), (int32_t)src.size(), dest, 4096, &info, &status); break;
                case 1: length = uidna_nameToUnicode(idna[o], src.data(), (int32_t)src.size(), dest, 4096, &info, &status); break;
                case 2: length = uidna_labelToASCII(idna[o], src.data(), (int32_t)src.size(), dest, 4096, &info, &status); break;
                default: length = uidna_labelToUnicode(idna[o], src.data(), (int32_t)src.size(), dest, 4096, &info, &status); break;
                }
                std::string out;
                char b[16];
                if (U_FAILURE(status)) { out = std::string("ERROR ") + u_errorName(status); }
                for (int32_t k = 0; U_SUCCESS(status) && k < length; k++) { snprintf(b, sizeof(b), "%s%X", k ? "." : "", dest[k]); out += b; }
                printf("%d\t%X\t%s\t%s %X %d\n", number, optionSets[o], names[f], out.c_str(), info.errors, info.isTransitionalDifferent ? 1 : 0);
            }
        }
    }
    return 0;
}

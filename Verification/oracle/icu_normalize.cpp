// Prints texts in the 4 normalization forms as ICU4C's Normalizer2 writes them, in the same form as "icu4s-verify
// normalize". Standard input: one text on each line, as code points in hexadecimal separated by spaces; "all": every
// code point alone (0 to 10FFFF without the surrogates). Each line of the output: the text, its NFC, NFD, NFKC, NFKD, FCD, FCC,
// then the quick check of the text in each form (Y, N, M: unorm2_quickCheck) and isNormalized (1, 0) in each (decision 170).

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>

#include "unicode/normalizer2.h"

using namespace icu;

static std::string hex(const UnicodeString &text) {
    std::string out;
    char buffer[16];
    for (int32_t i = 0; i < text.length(); i = text.moveIndex32(i, 1)) {
        snprintf(buffer, sizeof(buffer), out.empty() ? "%X" : " %X", text.char32At(i));
        out += buffer;
    }
    return out;
}

int main() {
    UErrorCode status = U_ZERO_ERROR;
    // And FCD and FCC (decision 171).
    const Normalizer2 *forms[] = {Normalizer2::getNFCInstance(status), Normalizer2::getNFDInstance(status),
                                  Normalizer2::getNFKCInstance(status), Normalizer2::getNFKDInstance(status),
                                  Normalizer2::getInstance(nullptr, "nfc", UNORM2_FCD, status),
                                  Normalizer2::getInstance(nullptr, "nfc", UNORM2_COMPOSE_CONTIGUOUS, status)};
    if (U_FAILURE(status)) { fprintf(stderr, "no normalizer: %s\n", u_errorName(status)); return 1; }
    auto line = [&](const UnicodeString &text) {
        std::string out = hex(text);
        for (const Normalizer2 *form : forms) {
            UErrorCode local = U_ZERO_ERROR;
            out += "\t" + hex(form->normalize(text, local));
        }
        for (const Normalizer2 *form : forms) {
            UErrorCode local = U_ZERO_ERROR;
            UNormalizationCheckResult check = form->quickCheck(text, local);
            out += check == UNORM_YES ? "\tY" : check == UNORM_NO ? "\tN" : "\tM";
        }
        for (const Normalizer2 *form : forms) {
            UErrorCode local = U_ZERO_ERROR;
            out += form->isNormalized(text, local) ? "\t1" : "\t0";
        }
        printf("%s\n", out.c_str());
    };
    static char input[65536];
    while (fgets(input, sizeof(input), stdin) != nullptr) {
        input[strcspn(input, "\n")] = 0;
        if (strcmp(input, "all") == 0) {
            for (UChar32 c = 0; c <= 0x10FFFF; c++) { if (c < 0xD800 || c > 0xDFFF) { line(UnicodeString(c)); } }
            continue;
        }
        UnicodeString text;
        for (char *part = strtok(input, " "); part != nullptr; part = strtok(nullptr, " ")) { text.append((UChar32)strtol(part, nullptr, 16)); }
        line(text);
    }
    return 0;
}

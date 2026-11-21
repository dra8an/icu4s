// Prints what ICU4C's charset detector gives, in the same form as "icu4s-verify charsetdetection": for each input
// (hexadecimal bytes on each line of standard input) and each setting (default; markup stripped), "<number>\t<setting>\t<name>|<language>|<confidence> ..." (ucsdet_detectAll, in its order), or
// "none".

#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <string>
#include <vector>

#include "unicode/ucsdet.h"

int main() {
    static char line[1 << 16];
    int number = 0;
    const char *settings[] = {"default", "strip"};
    while (fgets(line, sizeof(line), stdin) != nullptr) {
        number++;
        std::vector<char> bytes;
        for (char *p = strtok(line, " \n"); p; p = strtok(nullptr, " \n")) { bytes.push_back((char)strtol(p, nullptr, 16)); }
        for (int s = 0; s < 2; s++) {
            UErrorCode status = U_ZERO_ERROR;
            UCharsetDetector *csd = ucsdet_open(&status);
            if (s == 1) { ucsdet_enableInputFilter(csd, true); }
            // A real buffer also for an empty input (an empty vector gives a null pointer, which ICU4C takes as no text).
            static char empty[1];
            ucsdet_setText(csd, bytes.empty() ? empty : bytes.data(), (int32_t)bytes.size(), &status);
            int32_t found = 0;
            const UCharsetMatch **matches = ucsdet_detectAll(csd, &found, &status);
            std::string out;
            for (int32_t i = 0; matches != nullptr && i < found; i++) {
                UErrorCode e = U_ZERO_ERROR;
                const char *name = ucsdet_getName(matches[i], &e);
                const char *language = ucsdet_getLanguage(matches[i], &e);
                char b[128];
                snprintf(b, sizeof(b), "%s%s|%s|%d", i ? " " : "", name, language ? language : "", ucsdet_getConfidence(matches[i], &e));
                out += b;
            }
            printf("%d\t%s\t%s\n", number, settings[s], out.empty() ? "none" : out.c_str());
            ucsdet_close(csd);
        }
    }
    return 0;
}

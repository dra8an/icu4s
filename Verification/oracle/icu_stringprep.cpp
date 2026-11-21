// Prints what ICU4C's StringPrep gives, in the same form as "icu4s-verify stringprep": for each text (one on each line
// of standard input, hexadecimal code points; a "*" first: also with USPREP_ALLOW_UNASSIGNED) and each profile file,
// "<line>\t<profile>\t<option>\t<UTF-16 units of the result, or the error and its offset>".

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include "unicode/parseerr.h"
#include "unicode/usprep.h"
#include "unicode/utf16.h"
#include "unicode/utypes.h"

int main() {
    const char *files[] = {"rfc3491", "rfc3530cs", "rfc3530csci", "rfc3530mixp", "rfc3722", "rfc3920node", "rfc3920res", "rfc4011", "rfc4013",
                           "rfc4505", "rfc4518", "rfc4518ci"};
    std::vector<UStringPrepProfile *> profiles;
    for (const char *file : files) {
        UErrorCode status = U_ZERO_ERROR;
        profiles.push_back(usprep_open(nullptr, file, &status));
        if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", file, u_errorName(status)); return 1; }
    }
    static char line[4096];
    long number = 0;
    while (fgets(line, sizeof(line), stdin) != nullptr) {
        number++;
        bool both = line[0] == '*';
        std::vector<UChar> text;
        for (char *p = line + (both ? 1 : 0); *p && *p != '\n';) {
            while (*p == ' ') { p++; }
            if (!*p || *p == '\n') { break; }
            UChar32 c = (UChar32)strtol(p, &p, 16);
            if (c > 0xFFFF) { text.push_back(U16_LEAD(c)); text.push_back(U16_TRAIL(c)); } else { text.push_back((UChar)c); }
        }
        for (size_t f = 0; f < profiles.size(); f++) {
            for (int option = 0; option < (both ? 2 : 1); option++) {
                UChar out[1024];
                UErrorCode status = U_ZERO_ERROR;
                UParseError error;
                error.offset = -1;
                int32_t length = usprep_prepare(profiles[f], text.data(), (int32_t)text.size(), out, 1024,
                                                option ? USPREP_ALLOW_UNASSIGNED : USPREP_DEFAULT, &error, &status);
                printf("%ld\t%s\t%d\t", number, files[f], option);
                if (U_FAILURE(status)) {
                    printf("%s %d\n", u_errorName(status), error.offset);
                } else {
                    for (int32_t i = 0; i < length; i++) { printf(i ? ".%X" : "%X", out[i]); }
                    printf("\n");
                }
            }
        }
    }
    return 0;
}

// Prints the sort keys of ICU4C's collator, in the same form as "icu4s-verify collate": for each locale, each set of
// options and each string of the file, ucol_getSortKey in hexadecimal. Argument: a file with one string on each line.
// Standard input: one locale on each line. Each line of the output: locale, options, the number of the string, the key,
// and ucol_strcoll of the string before it (cyclic) with it, and of it with the string 7 places on (-1, 0, 1).

#include <cstdio>
#include <cstring>
#include <fstream>
#include <string>
#include <vector>

#include "unicode/ucol.h"
#include "unicode/ustring.h"
#include "unicode/uloc.h"

int main(int argc, char **argv) {
    std::vector<std::u16string> strings;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) {
        if (line.empty()) { continue; }
        UChar buffer[1024];
        int32_t length = 0;
        UErrorCode status = U_ZERO_ERROR;
        u_strFromUTF8(buffer, 1024, &length, line.c_str(), (int32_t)line.size(), &status);
        strings.push_back(std::u16string(reinterpret_cast<char16_t *>(buffer), length));
    }
    const char *names[] = {"default", "primary", "secondary", "shifted", "numeric", "upperFirst", "caseLevel", "identical"};
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        // BCP 47 to ICU4C's form ("de-u-co-phonebk" is "de@collation=phonebook").
        char icu[256];
        UErrorCode tagStatus = U_ZERO_ERROR;
        uloc_forLanguageTag(locale, icu, sizeof(icu), nullptr, &tagStatus);
        std::string name = strcmp(locale, "und") == 0 ? "root" : icu;
        for (int o = 0; o < 8; o++) {
            UErrorCode status = U_ZERO_ERROR;
            UCollator *coll = ucol_open(name.c_str(), &status);
            switch (o) {
            case 1: ucol_setStrength(coll, UCOL_PRIMARY); break;
            case 2: ucol_setStrength(coll, UCOL_SECONDARY); break;
            case 3: ucol_setAttribute(coll, UCOL_ALTERNATE_HANDLING, UCOL_SHIFTED, &status); break;
            case 4: ucol_setAttribute(coll, UCOL_NUMERIC_COLLATION, UCOL_ON, &status); break;
            case 5: ucol_setAttribute(coll, UCOL_CASE_FIRST, UCOL_UPPER_FIRST, &status); break;
            case 6: ucol_setAttribute(coll, UCOL_CASE_LEVEL, UCOL_ON, &status); break;
            case 7: ucol_setStrength(coll, UCOL_IDENTICAL); break;
            }
            for (size_t s = 0; s < strings.size(); s++) {
                uint8_t key[2048];
                int32_t n = ucol_getSortKey(coll, reinterpret_cast<const UChar *>(strings[s].data()), (int32_t)strings[s].size(), key, sizeof(key));
                std::string hex;
                char b[4];
                for (int32_t i = 0; i < n; i++) { snprintf(b, sizeof(b), "%02X", key[i]); hex += b; }
                // ucol_strcoll of the string before it and of the string 7 places on: -1, 0, 1.
                size_t p = (s + strings.size() - 1) % strings.size(), f = (s + 7) % strings.size();
                int c1 = ucol_strcoll(coll, reinterpret_cast<const UChar *>(strings[p].data()), (int32_t)strings[p].size(), reinterpret_cast<const UChar *>(strings[s].data()), (int32_t)strings[s].size());
                int c2 = ucol_strcoll(coll, reinterpret_cast<const UChar *>(strings[s].data()), (int32_t)strings[s].size(), reinterpret_cast<const UChar *>(strings[f].data()), (int32_t)strings[f].size());
                printf("%s\t%s\t%zu\t%s %d %d\n", locale, names[o], s + 1, U_SUCCESS(status) ? hex.c_str() : "ERROR", c1, c2);
            }
            ucol_close(coll);
        }
    }
    return 0;
}

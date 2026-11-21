// Prints what ICU4C's GenderInfo gives, in the same form as "icu4s-verify gender": for each locale (one on each line of
// standard input) and each list of genders (m male, f female, o other), "<locale>\t<list>\t<ugender_getListGender>".

#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

#include "unicode/ugender.h"

int main() {
    const char *lists[] = {"", "m", "f", "o", "mm", "ff", "oo", "mf", "fm", "mo", "fo", "om", "of", "mmf", "ffm", "fff", "mmm", "fmo"};
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        UErrorCode status = U_ZERO_ERROR;
        const UGenderInfo *info = ugender_getInstance(name.c_str(), &status);
        for (const char *list : lists) {
            std::vector<UGender> genders;
            for (const char *p = list; *p; p++) { genders.push_back(*p == 'm' ? UGENDER_MALE : *p == 'f' ? UGENDER_FEMALE : UGENDER_OTHER); }
            UErrorCode s = U_ZERO_ERROR;
            UGender g = ugender_getListGender(info, genders.data(), (int32_t)genders.size(), &s);
            printf("%s\t%s\t%d\n", locale, *list ? list : "-", U_SUCCESS(s) ? (int)g : -1);
        }
    }
    return 0;
}

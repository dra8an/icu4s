// Prints the region names that ICU4C gives, in the same form as the DumpAll app.
// Line 1 of the input: the region codes. Each next line: one locale (BCP 47, root is "und").

#include <stdio.h>
#include <string.h>

#include "unicode/uloc.h"
#include "unicode/ustring.h"

int main(void) {
    static char codesLine[8192], line[256];
    char *codes[512];
    int count = 0;
    if (fgets(codesLine, sizeof(codesLine), stdin) == NULL) { return 1; }
    for (char *code = strtok(codesLine, " \n"); code != NULL && count < 512; code = strtok(NULL, " \n")) { codes[count++] = code; }
    while (fgets(line, sizeof(line), stdin) != NULL) {
        char icuLocale[256];
        line[strcspn(line, "\n")] = 0;
        strcpy(icuLocale, strcmp(line, "und") == 0 ? "root" : line);
        for (char *c = icuLocale; *c; c++) { if (*c == '-') { *c = '_'; } }
        for (int i = 0; i < count; i++) {
            char region[16], utf8[512];
            UChar name[256];
            UErrorCode status = U_ZERO_ERROR;
            snprintf(region, sizeof(region), "und_%s", codes[i]);
            int32_t length = uloc_getDisplayCountry(region, icuLocale, name, 256, &status);
            u_strToUTF8(utf8, sizeof(utf8), NULL, name, length, &status);
            printf("%s\t%s\t%s\n", line, codes[i], utf8);
        }
    }
    return 0;
}

// Made the golden file Tests/Golden/icu4x-char16tries.txt (overnight 2026-12-02): the input is the D lines of the tries
// of ICU4X's components/collections/tests/data/char16trie/*.toml (their data arrays, in hex).
// Lists every (string, value) of each UCharsTrie of the input ("D <name> <hex units>"), as "E <name> <hex units of the
// string> <value>", with ICU4C's UCharsTrie::Iterator.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include "unicode/ucharstrie.h"
#include "unicode/unistr.h"
using namespace icu;
int main(int argc, char **argv) {
    FILE *f = fopen(argv[1], "r");
    static char line[1 << 20];
    while (fgets(line, sizeof line, f)) {
        if (line[0] != 'D') continue;
        char *at = line + 2;
        char name[256]; int n = 0;
        while (*at != ' ') { name[n++] = *at++; } name[n] = 0;
        std::vector<char16_t> units;
        while (*at && *at != '\n') { units.push_back((char16_t)strtol(at, &at, 16)); }
        printf("%s", line);
        UErrorCode status = U_ZERO_ERROR;
        UCharsTrie::Iterator it(units.data(), 0, status);
        while (it.next(status)) {
            const UnicodeString &s = it.getString();
            printf("E %s", name);
            printf(" ");
            for (int k = 0; k < s.length(); k++) printf("%s%x", k ? "." : "", s[k]);
            printf(" %d\n", it.getValue());
        }
        if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", name, u_errorName(status)); }
    }
    return 0;
}

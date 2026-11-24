// ICU4C's regular expressions on the cases of Verification/regex-set-cases.txt, in the same form as
// "icu4s-verify regex-sets" (decision 178): for each case, "<set>+" with uregex and every match (findNext), each
// "start-limit" in UTF-16 code units. The texts' \uXXXX escapes are read (u_unescape).

#include <cstdio>
#include <fstream>
#include <string>

#include "unicode/regex.h"
#include "unicode/ustring.h"

using namespace icu;

int main(int argc, char **argv) {
    std::ifstream file(argv[1]);
    int number = 0;
    for (std::string line; std::getline(file, line);) {
        if (line.empty() || line[0] == '#') { continue; }
        number++;
        size_t tab = line.find('\t');
        UnicodeString set = UnicodeString::fromUTF8(line.substr(0, tab)), text = UnicodeString::fromUTF8(line.substr(tab + 1)).unescape();
        UErrorCode status = U_ZERO_ERROR;
        RegexMatcher matcher(set + u"+", text, 0, status);
        std::string out;
        if (U_FAILURE(status)) {
            out = std::string("ERROR ") + u_errorName(status);
        } else {
            while (matcher.find(status) && U_SUCCESS(status)) {
                out += (out.empty() ? "" : ",") + std::to_string(matcher.start(status)) + "-" + std::to_string(matcher.end(status));
            }
            if (out.empty()) { out = "none"; }
        }
        printf("%d\t%s\n", number, out.c_str());
    }
    return 0;
}

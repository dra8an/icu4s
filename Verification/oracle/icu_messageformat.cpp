// Prints what ICU4C's MessageFormat gives, in the same form as "icu4s-verify messageformat": for each locale (one on
// each line of standard input) and each case of the file of the argument (Verification/messageformat-cases.txt),
// "<locale>\t<number>\t<result>" or "<locale>\t<number>\tERROR". The default time zone is UTC, or the zone of the second
// argument (decision 157).

#include <cstdio>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include <vector>

#include "unicode/msgfmt.h"
#include "unicode/timezone.h"

using namespace icu;

int main(int argc, char **argv) {
    TimeZone::adoptDefault(TimeZone::createTimeZone(argc > 2 ? UnicodeString::fromUTF8(argv[2]) : UnicodeString(u"UTC")));
    std::vector<std::vector<std::string>> cases;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) {
        if (line.empty() || line[0] == '#') { continue; }
        std::vector<std::string> fields;
        size_t start = 0, tab;
        while ((tab = line.find('\t', start)) != std::string::npos) { fields.push_back(line.substr(start, tab - start)); start = tab + 1; }
        fields.push_back(line.substr(start));
        cases.push_back(fields);
    }
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        for (size_t n = 0; n < cases.size(); n++) {
            const std::vector<std::string> &c = cases[n];
            UErrorCode status = U_ZERO_ERROR;
            MessageFormat format(UnicodeString::fromUTF8(c[0]), Locale(name.c_str()), status);
            std::vector<Formattable> args;
            std::vector<UnicodeString> names;
            for (size_t k = 1; k < c.size(); k++) {
                std::string token = c[k];
                size_t eq = token.find('=');
                if (eq != std::string::npos && eq < token.find(':')) { names.push_back(UnicodeString::fromUTF8(token.substr(0, eq))); token = token.substr(eq + 1); }
                char kind = token[0];
                std::string value = token.substr(2);
                if (kind == 's') { args.push_back(Formattable(UnicodeString::fromUTF8(value))); }
                else if (kind == 'd') { args.push_back(Formattable(strtod(value.c_str(), nullptr))); }
                else if (kind == 'i') { args.push_back(Formattable((int64_t)strtoll(value.c_str(), nullptr, 10))); }
                else { args.push_back(Formattable(strtod(value.c_str(), nullptr) * 1000.0, Formattable::kIsDate)); }
            }
            UnicodeString result;
            if (U_SUCCESS(status)) {
                if (names.empty()) {
                    FieldPosition ignore;
                    format.format(args.data(), (int32_t)args.size(), result, ignore, status);
                } else {
                    format.format(names.data(), args.data(), (int32_t)args.size(), result, status);
                }
            }
            std::string out;
            result.toUTF8String(out);
            printf("%s\t%zu\t%s\n", locale, n + 1, U_SUCCESS(status) ? out.c_str() : "ERROR");
        }
    }
    return 0;
}

// Prints numbers in the numbering systems that ICU4C writes by rules, in the same form as "icu4s-verify rule-numbers".
// Arguments: a file with one numbering system on each line ("hant"), a file with one number on each line.
// Standard input: one locale on each line (BCP 47). For each, NumberFormat::createInstance of the locale with the
// keyword numbers=<system>: ICU4C gives its rule-based number format for such a system.
// Each line of the output: locale, system, number, the text.
#include <unicode/numfmt.h>
#include <unicode/uloc.h>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <string>
#include <vector>

using namespace icu;

static std::vector<std::string> lines(const char *path) {
    std::vector<std::string> result;
    std::ifstream file(path);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { result.push_back(line); } }
    return result;
}

int main(int argc, char **argv) {
    std::vector<std::string> systems = lines(argv[1]), numbers = lines(argv[2]);
    static char tag[256], id[512];
    while (fgets(tag, sizeof(tag), stdin) != nullptr) {
        tag[strcspn(tag, "\n")] = 0;
        std::string out;
        for (const auto &system : systems) {
            UErrorCode status = U_ZERO_ERROR;
            uloc_forLanguageTag(tag, id, sizeof(id), nullptr, &status);
            uloc_setKeywordValue("numbers", system.c_str(), id, sizeof(id), &status);
            LocalPointer<NumberFormat> format(NumberFormat::createInstance(Locale(id), status));
            for (const auto &number : numbers) {
                std::string text = "ERROR";
                if (U_SUCCESS(status)) {
                    UnicodeString result;
                    format->format(strtod(number.c_str(), nullptr), result);
                    text.clear();
                    result.toUTF8String(text);
                }
                out += std::string(tag) + "\t" + system + "\t" + number + "\t" + text + "\n";
            }
        }
        fputs(out.c_str(), stdout);
    }
}

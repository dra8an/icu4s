// Prints display names as ICU4C's LocaleDisplayNames gives them, in the same form as "icu4s-verify localenames".
// Argument: a file with one item on each line:
//   locale <identifier>      the name of a whole locale ("zh-Hant-TW"); ICU4C gets the identifier as it is
//   language <code>          script <code>      region <code>      variant <code>      key <key>
//   keyvalue <key> <value>
// and for the older functions of ICU4C (uloc_getDisplayName and its parts), which have no settings:
//   uname <identifier>       ulanguage <identifier>      uscript <identifier>      ucountry <identifier>
//   uvariant <identifier>    ukeyword <keyword>          uvalue <keyword> <identifier>
// Standard input: one display locale on each line (BCP 47, root is "und").
// Each line of the output: display locale, settings, item, the name. "NULL": no name.
// The settings: std, dialect, short, dialect-short, nosub (no code in the place of a name), menu, alone, sentence
// (the 3 capitalization contexts).

#include <cstdio>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include <vector>

#include "unicode/locdspnm.h"
#include "unicode/uloc.h"
#include "unicode/unistr.h"

using namespace icu;

static std::vector<std::string> lines(const char *path) {
    std::vector<std::string> result;
    std::ifstream file(path);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { result.push_back(line); } }
    return result;
}

static std::string icuName(std::string name) {
    if (name == "und") { return "root"; }
    for (char &c : name) { if (c == '-') { c = '_'; } }
    return name;
}

int main(int argc, char **argv) {
    static char locale[256];
    std::vector<std::string> items = lines(argv[1]);
    struct Settings { const char *name; UDisplayContext contexts[4]; };
    const Settings all[] = {
        {"std", {UDISPCTX_STANDARD_NAMES, UDISPCTX_CAPITALIZATION_NONE, UDISPCTX_LENGTH_FULL, UDISPCTX_SUBSTITUTE}},
        {"dialect", {UDISPCTX_DIALECT_NAMES, UDISPCTX_CAPITALIZATION_NONE, UDISPCTX_LENGTH_FULL, UDISPCTX_SUBSTITUTE}},
        {"short", {UDISPCTX_STANDARD_NAMES, UDISPCTX_CAPITALIZATION_NONE, UDISPCTX_LENGTH_SHORT, UDISPCTX_SUBSTITUTE}},
        {"dialect-short", {UDISPCTX_DIALECT_NAMES, UDISPCTX_CAPITALIZATION_NONE, UDISPCTX_LENGTH_SHORT, UDISPCTX_SUBSTITUTE}},
        {"nosub", {UDISPCTX_STANDARD_NAMES, UDISPCTX_CAPITALIZATION_NONE, UDISPCTX_LENGTH_FULL, UDISPCTX_NO_SUBSTITUTE}},
        {"menu", {UDISPCTX_STANDARD_NAMES, UDISPCTX_CAPITALIZATION_FOR_UI_LIST_OR_MENU, UDISPCTX_LENGTH_FULL, UDISPCTX_SUBSTITUTE}},
        {"alone", {UDISPCTX_STANDARD_NAMES, UDISPCTX_CAPITALIZATION_FOR_STANDALONE, UDISPCTX_LENGTH_FULL, UDISPCTX_SUBSTITUTE}},
        {"sentence", {UDISPCTX_STANDARD_NAMES, UDISPCTX_CAPITALIZATION_FOR_BEGINNING_OF_SENTENCE, UDISPCTX_LENGTH_FULL, UDISPCTX_SUBSTITUTE}},
    };
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        Locale display = Locale::createFromName(icuName(locale).c_str());
        for (const Settings &settings : all) {
            UDisplayContext contexts[4];
            memcpy(contexts, settings.contexts, sizeof(contexts));
            std::unique_ptr<LocaleDisplayNames> names(LocaleDisplayNames::createInstance(display, contexts, 4));
            for (const std::string &item : items) {
                size_t space = item.find(' ');
                std::string kind = item.substr(0, space), code = item.substr(space + 1);
                UnicodeString text;
                if (kind[0] == 'u') {
                    // The older functions: once for each display locale.
                    if (strcmp(settings.name, "std") != 0) { continue; }
                    static UChar buffer[1024];
                    UErrorCode status = U_ZERO_ERROR;
                    int32_t length = 0;
                    const char *in = display.getName();
                    if (kind == "uname") {
                        length = uloc_getDisplayName(code.c_str(), in, buffer, 1024, &status);
                    } else if (kind == "ulanguage") {
                        length = uloc_getDisplayLanguage(code.c_str(), in, buffer, 1024, &status);
                    } else if (kind == "uscript") {
                        length = uloc_getDisplayScript(code.c_str(), in, buffer, 1024, &status);
                    } else if (kind == "ucountry") {
                        length = uloc_getDisplayCountry(code.c_str(), in, buffer, 1024, &status);
                    } else if (kind == "uvariant") {
                        length = uloc_getDisplayVariant(code.c_str(), in, buffer, 1024, &status);
                    } else if (kind == "ukeyword") {
                        length = uloc_getDisplayKeyword(code.c_str(), in, buffer, 1024, &status);
                    } else {
                        size_t second = code.find(' ');
                        length = uloc_getDisplayKeywordValue(code.substr(second + 1).c_str(), code.substr(0, second).c_str(), in, buffer, 1024, &status);
                    }
                    if (U_FAILURE(status)) { text.setToBogus(); } else { text.setTo(buffer, length); }
                } else if (kind == "locale") {
                    names->localeDisplayName(code.c_str(), text);
                } else if (kind == "language") {
                    names->languageDisplayName(code.c_str(), text);
                } else if (kind == "script") {
                    names->scriptDisplayName(code.c_str(), text);
                } else if (kind == "region") {
                    names->regionDisplayName(code.c_str(), text);
                } else if (kind == "variant") {
                    names->variantDisplayName(code.c_str(), text);
                } else if (kind == "key") {
                    names->keyDisplayName(code.c_str(), text);
                } else {
                    size_t second = code.find(' ');
                    names->keyValueDisplayName(code.substr(0, second).c_str(), code.substr(second + 1).c_str(), text);
                }
                std::string utf8 = "NULL";
                if (!text.isBogus()) { utf8.clear(); text.toUTF8String(utf8); }
                printf("%s\t%s\t%s\t%s\n", locale, settings.name, item.c_str(), utf8.c_str());
            }
        }
    }
    return 0;
}

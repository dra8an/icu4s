// Prints the boundaries of grapheme clusters, words, sentences and lines as ICU4C's BreakIterator finds them, in the same form
// as "icu4s-verify segment". Argument: a file with one text on each line ("\n", "\r" and "\t" are a line feed, a carriage
// return and a tab). Standard input: one locale on each line. Each line of the output: locale, kind, the number of the
// text, the boundaries as offsets in UTF-16 units (for words and lines: offset/rule status).

#include <cstdio>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include <vector>

#include "unicode/brkiter.h"

using namespace icu;

int main(int argc, char **argv) {
    std::vector<UnicodeString> texts;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) {
        if (line.empty()) { continue; }
        std::string text;
        for (size_t i = 0; i < line.size(); i++) {
            if (line[i] == '\\' && i + 1 < line.size() && (line[i + 1] == 'n' || line[i + 1] == 'r' || line[i + 1] == 't')) {
                text += line[i + 1] == 'n' ? '\n' : line[i + 1] == 'r' ? '\r' : '\t';
                i++;
            } else {
                text += line[i];
            }
        }
        texts.push_back(UnicodeString::fromUTF8(text));
    }
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        Locale icuLocale = Locale::createFromName(name.c_str());
        UErrorCode status = U_ZERO_ERROR;
        std::unique_ptr<BreakIterator> kinds[] = {
            std::unique_ptr<BreakIterator>(BreakIterator::createCharacterInstance(icuLocale, status)),
            std::unique_ptr<BreakIterator>(BreakIterator::createWordInstance(icuLocale, status)),
            std::unique_ptr<BreakIterator>(BreakIterator::createSentenceInstance(icuLocale, status)),
            std::unique_ptr<BreakIterator>(BreakIterator::createLineInstance(icuLocale, status))};
        const char *names[] = {"grapheme", "word", "sentence", "line"};
        for (size_t t = 0; t < texts.size(); t++) {
            for (int k = 0; k < 4; k++) {
                BreakIterator *it = kinds[k].get();
                it->setText(texts[t]);
                std::string out;
                char buffer[32];
                for (int32_t b = it->first(); b != BreakIterator::DONE; b = it->next()) {
                    if (k == 1 || k == 3) { snprintf(buffer, sizeof(buffer), out.empty() ? "%d/%d" : " %d/%d", b, b == 0 ? 0 : it->getRuleStatus()); }
                    else { snprintf(buffer, sizeof(buffer), out.empty() ? "%d" : " %d", b); }
                    out += buffer;
                }
                printf("%s\t%s\t%zu\t%s\n", locale, names[k], t + 1, out.c_str());
            }
        }
    }
    return 0;
}

// Prints what ICU4C's AlphabeticIndex gives, in the same form as "icu4s-verify alphaindex": for each locale (one on each
// line of standard input), "<locale>\tlabels\t<label>|<type> ..." (the visible buckets of the immutable index) and for
// each name of the file of the argument "<locale>\t<number>\t<bucket index>".

#include <cstdio>
#include <cstring>
#include <fstream>
#include <memory>
#include <string>
#include <vector>

#include "unicode/alphaindex.h"
#include "unicode/unistr.h"

using namespace icu;

int main(int argc, char **argv) {
    std::vector<UnicodeString> names;
    std::ifstream file(argv[1]);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { names.push_back(UnicodeString::fromUTF8(line)); } }
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string icuName = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : icuName) { if (c == '-') { c = '_'; } }
        UErrorCode status = U_ZERO_ERROR;
        AlphabeticIndex index(Locale(icuName.c_str()), status);
        std::unique_ptr<AlphabeticIndex::ImmutableIndex> immutable(index.buildImmutableIndex(status));
        if (U_FAILURE(status)) { printf("%s\tlabels\tERROR %s\n", locale, u_errorName(status)); continue; }
        std::string labels;
        for (int32_t i = 0; i < immutable->getBucketCount(); i++) {
            const AlphabeticIndex::Bucket *bucket = immutable->getBucket(i);
            std::string label;
            bucket->getLabel().toUTF8String(label);
            labels += (i ? " " : "") + label + "|" + std::to_string(bucket->getLabelType());
        }
        printf("%s\tlabels\t%s\n", locale, labels.c_str());
        for (size_t n = 0; n < names.size(); n++) {
            printf("%s\t%zu\t%d\n", locale, n + 1, immutable->getBucketIndex(names[n], status));
        }
    }
    return 0;
}

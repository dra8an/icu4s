// Prints what ICU4C's AlphabeticIndex gives, in the same form as "icu4s-verify alphaindex": for each locale (one on each
// line of standard input), "<locale>\tlabels\t<label>|<type> ..." (the visible buckets of the immutable index) and for
// each name of the file of the argument "<locale>\t<number>\t<bucket index>". Decision 155: the same with the labels of
// English added (addLabels(Locale::getEnglish())) as "labels-english" and "e<number>", and the names as records of the
// index: for each bucket "<locale>\tsection\t<bucket index>\t<label>\t<the numbers of its names, in order>".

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
        // With the labels of English.
        AlphabeticIndex english(Locale(icuName.c_str()), status);
        english.addLabels(Locale::getEnglish(), status);
        std::unique_ptr<AlphabeticIndex::ImmutableIndex> englishIndex(english.buildImmutableIndex(status));
        if (U_FAILURE(status)) { printf("%s\tlabels-english\tERROR %s\n", locale, u_errorName(status)); continue; }
        labels.clear();
        for (int32_t i = 0; i < englishIndex->getBucketCount(); i++) {
            const AlphabeticIndex::Bucket *bucket = englishIndex->getBucket(i);
            std::string label;
            bucket->getLabel().toUTF8String(label);
            labels += (i ? " " : "") + label + "|" + std::to_string(bucket->getLabelType());
        }
        printf("%s\tlabels-english\t%s\n", locale, labels.c_str());
        for (size_t n = 0; n < names.size(); n++) {
            printf("%s\te%zu\t%d\n", locale, n + 1, englishIndex->getBucketIndex(names[n], status));
        }
        // The names as records: the buckets with their records, sorted by ICU4C.
        AlphabeticIndex records(Locale(icuName.c_str()), status);
        for (size_t n = 0; n < names.size(); n++) { records.addRecord(names[n], reinterpret_cast<const void *>(n + 1), status); }
        records.resetBucketIterator(status);
        for (int32_t b = 0; records.nextBucket(status); b++) {
            std::string label, numbers;
            records.getBucketLabel().toUTF8String(label);
            records.resetRecordIterator();
            while (records.nextRecord(status)) {
                numbers += (numbers.empty() ? "" : ",") + std::to_string(reinterpret_cast<size_t>(records.getRecordData()));
            }
            printf("%s\tsection\t%d\t%s\t%s\n", locale, b, label.c_str(), numbers.c_str());
        }
    }
    return 0;
}

// The speed of ICU4C on the operations of "icu4s-verify bench" (decision 176), on the same inputs: collation compare
// (every pair of Verification/collation-strings.txt) and sort keys in 4 locales, NFC and NFD of the texts of
// Verification/bench-texts.txt (and of their NFD), isNormalized, grapheme, word and line breaks, a decimal number
// format (grouping off, 2 fraction digits: a DecimalNumber is written with its own digits) and a date-time format in
// German. Each line: the operation, nanoseconds for one operation (the best of 5 runs),
// a checksum (so that the work is not optimized away; it is not compared).

#include <chrono>
#include <cstdio>
#include <fstream>
#include <functional>
#include <string>
#include <vector>

#include "unicode/brkiter.h"
#include "unicode/coll.h"
#include "unicode/datefmt.h"
#include "unicode/normalizer2.h"
#include "unicode/numberformatter.h"
#include "unicode/timezone.h"

using namespace icu;

static std::vector<UnicodeString> lines(const char *path) {
    std::vector<UnicodeString> out;
    std::ifstream file(path);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) out.push_back(UnicodeString::fromUTF8(line)); }
    return out;
}

static void run(const char *name, long count, const std::function<long()> &body) {
    double best = 1e30;
    long sum = 0;
    for (int i = 0; i < 5; i++) {
        auto start = std::chrono::steady_clock::now();
        sum = body();
        double ns = std::chrono::duration<double, std::nano>(std::chrono::steady_clock::now() - start).count();
        if (ns < best) { best = ns; }
    }
    printf("%s\t%.1f\t%ld\n", name, best / count, sum);
}

int main(int argc, char **argv) {
    UErrorCode status = U_ZERO_ERROR;
    std::vector<UnicodeString> strings = lines(argv[1]), texts = lines(argv[2]);
    for (const char *locale : {"en", "de", "ja", "zh"}) {
        Collator *c = Collator::createInstance(Locale(locale), status);
        long pairs = (long)strings.size() * (long)strings.size();
        run((std::string("compare-") + locale).c_str(), pairs * 10, [&] {
            long s = 0;
            for (int r = 0; r < 10; r++) { for (auto &a : strings) { for (auto &b : strings) { s += c->compare(a, b, status); } } }
            return s;
        });
        run((std::string("sortkey-") + locale).c_str(), (long)strings.size() * 20, [&] {
            long s = 0;
            uint8_t key[512];
            for (int r = 0; r < 20; r++) { for (auto &a : strings) { s += c->getSortKey(a, key, sizeof(key)); } }
            return s;
        });
        delete c;
    }
    const Normalizer2 *nfc = Normalizer2::getNFCInstance(status), *nfd = Normalizer2::getNFDInstance(status);
    std::vector<UnicodeString> all = texts;
    for (auto &t : texts) { all.push_back(nfd->normalize(t, status)); }
    run("nfc", (long)all.size() * 1000, [&] { long s = 0; for (int r = 0; r < 1000; r++) { for (auto &t : all) { s += nfc->normalize(t, status).length(); } } return s; });
    run("nfd", (long)all.size() * 1000, [&] { long s = 0; for (int r = 0; r < 1000; r++) { for (auto &t : all) { s += nfd->normalize(t, status).length(); } } return s; });
    run("nfc-isNormalized", (long)all.size() * 1000, [&] { long s = 0; for (int r = 0; r < 1000; r++) { for (auto &t : all) { s += nfc->isNormalized(t, status); } } return s; });
    auto breaks = [&](const char *name, BreakIterator *b) {
        run(name, (long)texts.size() * 1000, [&] {
            long s = 0;
            for (int r = 0; r < 1000; r++) { for (auto &t : texts) { b->setText(t); for (int32_t p = b->first(); p != BreakIterator::DONE; p = b->next()) { s += 1; } } }
            return s;
        });
        delete b;
    };
    breaks("grapheme", BreakIterator::createCharacterInstance(Locale("en"), status));
    breaks("word", BreakIterator::createWordInstance(Locale("en"), status));
    breaks("line", BreakIterator::createLineInstance(Locale("en"), status));
    number::LocalizedNumberFormatter numbers = number::NumberFormatter::withLocale(Locale("de")).grouping(UNUM_GROUPING_OFF)
        .precision(number::Precision::fixedFraction(2));
    std::vector<std::string> decimals;
    for (int i = 0; i < 2000; i++) { char fraction[8];
        snprintf(fraction, sizeof(fraction), ".%02d", i % 100);
        decimals.push_back(std::to_string((long)i * 7919 - 5000000) + fraction); }
    run("number-de", 2000, [&] { long s = 0; for (auto &d : decimals) { s += numbers.formatDecimal(d.c_str(), status).toString(status).length(); } return s; });
    DateFormat *dates = DateFormat::createDateTimeInstance(DateFormat::kMedium, DateFormat::kShort, Locale("de"));
    dates->setTimeZone(*TimeZone::getGMT());
    run("date-de", 2000, [&] {
        long s = 0;
        for (int i = 0; i < 2000; i++) { UnicodeString out; dates->format((UDate)(1700000000000.0 + i * 86400000.0 * 3.7), out); s += out.length(); }
        return s;
    });
    delete dates;
    return 0;
}

// The ICU4C side of the benchmarks (Tests/Benchmark/method.md): the same rows, inputs and outputs as
// Sources/Benchmark/*.swift. Each row is timed twice: the bar (ICU4C as a Swift app calls it: its UTF-8 API where it
// has one, else with the conversion from and to UTF-8) and the context (its best path, on UTF-16 made ahead of time).
// The hash is of the bar's UTF-8 outputs: FNV-1a over each output's bytes, with 0xFF after each.
//     bench <corpora folder> [row prefix ...]
// Each line: the row, the nanoseconds of one operation for the bar and for the context, the hash.

#include <chrono>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <functional>
#include <memory>
#include <string>
#include <vector>

#include <unicode/brkiter.h>
#include <unicode/coll.h>
#include <unicode/datefmt.h>
#include <unicode/locid.h>
#include <unicode/normalizer2.h>
#include <unicode/numberformatter.h>
#include <unicode/plurrule.h>
#include <unicode/timezone.h>
#include <unicode/ucasemap.h>
#include <unicode/ucol.h>
#include <unicode/unistr.h>
#include <unicode/ustring.h>
#include <unicode/utext.h>

using namespace icu;

static std::vector<std::string> filters;

struct Hash {
    uint64_t value = 0xcbf29ce484222325ULL;
    void add(const char *bytes, size_t count) {
        for (size_t i = 0; i < count; i++) { value = (value ^ (uint8_t)bytes[i]) * 0x100000001b3ULL; }
        value = (value ^ 0xFF) * 0x100000001b3ULL;
    }
    void add(const std::string &text) { add(text.data(), text.size()); }
    void add(const char *text) { add(text, strlen(text)); }
    void add(const UnicodeString &text) { std::string utf8; text.toUTF8String(utf8); add(utf8); }
};

static bool selected(const std::string &name) {
    if (filters.empty()) { return true; }
    for (auto &f : filters) { if (name.compare(0, f.size(), f) == 0) { return true; } }
    return false;
}

// The nanoseconds of one operation: the best of 7 rounds of at least 10 ms each, after a round of warm-up.
static double timeOf(int items, const std::function<uint64_t()> &body, uint64_t *hash) {
    using clock = std::chrono::steady_clock;
    auto start = clock::now();
    uint64_t h = body();
    double first = std::chrono::duration<double>(clock::now() - start).count();
    int repeats = std::max(1, (int)(0.010 / std::max(first, 1e-9)) + 1);
    double best = 1e300;
    for (int round = 0; round < 7; round++) {
        auto t0 = clock::now();
        for (int r = 0; r < repeats; r++) { h = body(); }
        double ns = std::chrono::duration<double, std::nano>(clock::now() - t0).count();
        best = std::min(best, ns / (double)(repeats * std::max(items, 1)));
    }
    if (hash) { *hash = h; }
    return best;
}

static void row(const std::string &name, int items, const std::function<uint64_t()> &bar, const std::function<uint64_t()> &context) {
    if (!selected(name)) { return; }
    uint64_t hash = 0;
    double barTime = timeOf(items, bar, &hash);
    double contextTime = context ? timeOf(items, context, nullptr) : barTime;
    printf("%s\t%.1f\t%.1f\t%llx\n", name.c_str(), barTime, contextTime, (unsigned long long)hash);
    fflush(stdout);
}

static std::vector<std::string> corpus(const std::string &folder, const std::string &locale) {
    std::ifstream in(folder + "/" + locale + ".txt");
    std::vector<std::string> lines;
    for (std::string line; std::getline(in, line);) { if (!line.empty()) { lines.push_back(line); } }
    return lines;
}

static std::vector<UnicodeString> utf16(const std::vector<std::string> &lines) {
    std::vector<UnicodeString> out;
    for (auto &line : lines) { out.push_back(UnicodeString::fromUTF8(line)); }
    return out;
}

// UTF-8 to UTF-16 and back, as a careful app does it (ICU4C's own functions).
static UnicodeString fromUTF8(const std::string &text) { return UnicodeString::fromUTF8(text); }
static std::string toUTF8(const UnicodeString &text) { std::string out; text.toUTF8String(out); return out; }

// --- Collation ---

static void collationRows(const std::string &folder) {
    for (const char *locale : {"en", "de", "ja", "zh"}) {
        auto lines = corpus(folder, locale);
        auto wide = utf16(lines);
        UErrorCode status = U_ZERO_ERROR;
        std::unique_ptr<Collator> collator(Collator::createInstance(Locale(locale), status));
        collator->setAttribute(UCOL_NORMALIZATION_MODE, UCOL_ON, status);   // icu4s always normalizes
        UCollator *ucol = collator->toUCollator();
        std::string base = std::string("collation.");
        row(base + "compare." + locale, (int)lines.size() - 1, [&] {
            Hash hash; UErrorCode e = U_ZERO_ERROR;
            for (size_t i = 0; i + 1 < lines.size(); i++) {
                int r = ucol_strcollUTF8(ucol, lines[i].data(), (int32_t)lines[i].size(), lines[i + 1].data(), (int32_t)lines[i + 1].size(), &e);
                hash.add(r < 0 ? "-1" : r > 0 ? "1" : "0");
            }
            return hash.value;
        }, [&] {
            uint64_t sink = 0;
            for (size_t i = 0; i + 1 < wide.size(); i++) { sink += (uint64_t)(collator->compare(wide[i], wide[i + 1]) + 1); }
            return sink;
        });
        row(base + "sortkey." + locale, (int)lines.size(), [&] {
            Hash hash; uint8_t key[2048];
            for (auto &line : lines) {
                UnicodeString text = fromUTF8(line);
                int32_t n = collator->getSortKey(text, key, sizeof key);
                hash.add((const char *)key, n);   // with the terminating 0, as icu4s's key has it
            }
            return hash.value;
        }, [&] {
            uint64_t sink = 0; uint8_t key[2048];
            for (auto &text : wide) { sink += collator->getSortKey(text, key, sizeof key); }
            return sink;
        });
        row(base + "create." + locale, 1, [&] {
            Hash hash; UErrorCode e = U_ZERO_ERROR;
            std::unique_ptr<Collator> made(Collator::createInstance(Locale(locale), e));
            made->setAttribute(UCOL_NORMALIZATION_MODE, UCOL_ON, e);
            hash.add(made->compare(UnicodeString("a"), UnicodeString("b")) < 0 ? "-1" : "x");
            return hash.value;
        }, nullptr);
    }
}

// --- Normalization ---

static void normalizationRows(const std::string &folder) {
    UErrorCode status = U_ZERO_ERROR;
    const Normalizer2 *nfc = Normalizer2::getNFCInstance(status), *nfkc = Normalizer2::getNFKCInstance(status);
    const Normalizer2 *nfd = Normalizer2::getNFDInstance(status), *nfkd = Normalizer2::getNFKDInstance(status);
    for (const char *locale : {"en", "vi", "hi", "ko"}) {
        auto composed = corpus(folder, locale);
        std::vector<std::string> decomposed;
        for (auto &line : composed) { UErrorCode e = U_ZERO_ERROR; decomposed.push_back(toUTF8(nfd->normalize(fromUTF8(line), e))); }
        auto wideComposed = utf16(composed), wideDecomposed = utf16(decomposed);
        auto one = [&](const std::string &name, const Normalizer2 *n, std::vector<std::string> &input, std::vector<UnicodeString> &wide) {
            row(name, (int)input.size(), [&] {
                Hash hash;
                for (auto &line : input) {
                    std::string out; StringByteSink<std::string> sink(&out); UErrorCode e = U_ZERO_ERROR;
                    n->normalizeUTF8(0, line, sink, nullptr, e);
                    hash.add(out);
                }
                return hash.value;
            }, [&] {
                uint64_t sum = 0;
                for (auto &text : wide) { UErrorCode e = U_ZERO_ERROR; sum += n->normalize(text, e).length(); }
                return sum;
            });
        };
        std::string l = locale;
        one("normalization.nfc.composed." + l, nfc, composed, wideComposed);
        one("normalization.nfc.decomposed." + l, nfc, decomposed, wideDecomposed);
        one("normalization.nfkc.composed." + l, nfkc, composed, wideComposed);
        one("normalization.nfkc.decomposed." + l, nfkc, decomposed, wideDecomposed);
        one("normalization.nfd.composed." + l, nfd, composed, wideComposed);
        one("normalization.nfkd.composed." + l, nfkd, composed, wideComposed);
        row("normalization.isnfc.composed." + l, (int)composed.size(), [&] {
            Hash hash;
            for (auto &line : composed) { UErrorCode e = U_ZERO_ERROR; hash.add(nfc->isNormalizedUTF8(line, e) ? "1" : "0"); }
            return hash.value;
        }, [&] {
            uint64_t sum = 0;
            for (auto &text : wideComposed) { UErrorCode e = U_ZERO_ERROR; sum += nfc->isNormalized(text, e); }
            return sum;
        });
    }
}

// --- Segmentation: the boundaries as offsets in UTF-8 bytes (utext_openUTF8 gives them directly) ---

static void segmentationRows(const std::string &folder) {
    for (const char *locale : {"en", "ar", "hi", "th", "ja", "zh"}) {
        auto lines = corpus(folder, locale);
        auto wide = utf16(lines);
        UErrorCode status = U_ZERO_ERROR;
        struct Kind { const char *name; BreakIterator *iterator; };
        Kind kinds[] = {{"grapheme", BreakIterator::createCharacterInstance(Locale(locale), status)},
                        {"word", BreakIterator::createWordInstance(Locale(locale), status)},
                        {"line", BreakIterator::createLineInstance(Locale(locale), status)},
                        {"sentence", BreakIterator::createSentenceInstance(Locale(locale), status)}};
        for (auto &kind : kinds) {
            row(std::string("segmentation.") + kind.name + "." + locale, (int)lines.size(), [&] {
                Hash hash; UText text = UTEXT_INITIALIZER;
                for (auto &line : lines) {
                    UErrorCode e = U_ZERO_ERROR;
                    utext_openUTF8(&text, line.data(), (int64_t)line.size(), &e);
                    kind.iterator->setText(&text, e);
                    std::string out;
                    for (int32_t b = kind.iterator->first(); b != BreakIterator::DONE; b = kind.iterator->next()) {
                        if (!out.empty()) { out += ' '; }
                        out += std::to_string(b);
                    }
                    hash.add(out);
                }
                utext_close(&text);
                return hash.value;
            }, [&] {
                uint64_t sum = 0;
                for (auto &text : wide) {
                    kind.iterator->setText(text);
                    for (int32_t b = kind.iterator->first(); b != BreakIterator::DONE; b = kind.iterator->next()) { sum += b; }
                }
                return sum;
            });
            delete kind.iterator;
        }
    }
}

// --- Case mapping ---

static void caseRows(const std::string &folder) {
    const char *pairs[][2] = {{"en", "en"}, {"de", "de"}, {"el", "el"}, {"ru", "ru"}, {"tr", "en"}};
    for (auto &pair : pairs) {
        auto lines = corpus(folder, pair[1]);
        auto wide = utf16(lines);
        UErrorCode status = U_ZERO_ERROR;
        UCaseMap *map = ucasemap_open(pair[0], 0, &status);
        Locale locale(pair[0]);
        for (int upper = 1; upper >= 0; upper--) {
            row(std::string("case.") + (upper ? "upper." : "lower.") + pair[0], (int)lines.size(), [&] {
                Hash hash; char out[4096];
                for (auto &line : lines) {
                    UErrorCode e = U_ZERO_ERROR;
                    int32_t n = upper ? ucasemap_utf8ToUpper(map, out, sizeof out, line.data(), (int32_t)line.size(), &e)
                                      : ucasemap_utf8ToLower(map, out, sizeof out, line.data(), (int32_t)line.size(), &e);
                    hash.add(out, n);
                }
                return hash.value;
            }, [&] {
                uint64_t sum = 0;
                for (auto &text : wide) { UnicodeString copy(text); sum += (upper ? copy.toUpper(locale) : copy.toLower(locale)).length(); }
                return sum;
            });
        }
        ucasemap_close(map);
    }
}

// --- Numbers, plurals, dates ---

static std::vector<std::string> benchNumbers() {
    std::vector<std::string> out;
    for (long long i = 0; i < 2000; i++) {
        long long cents = i * 7919 * 313 % 10000000000LL - 5000000000LL;
        unsigned long long magnitude = cents < 0 ? -cents : cents;
        std::string text = std::to_string(magnitude / 100);
        unsigned long long fraction = magnitude % 100;
        if (fraction != 0) { text += fraction % 10 == 0 ? "." + std::to_string(fraction / 10) : (fraction < 10 ? ".0" : ".") + std::to_string(fraction); }
        out.push_back((cents < 0 ? "-" : "") + text);
    }
    return out;
}

static void numberRows() {
    auto values = benchNumbers();
    for (const char *name : {"en", "de", "ar", "hi", "ja"}) {
        Locale locale(name);
        using namespace number;
        struct Kind { const char *name; LocalizedNumberFormatter formatter; };
        Kind kinds[] = {{"decimal", NumberFormatter::withLocale(locale)},
                        {"percent", NumberFormatter::withLocale(locale).unit(NoUnit::percent())},
                        {"currency", NumberFormatter::withLocale(locale).unit(CurrencyUnit(u"EUR", *new UErrorCode(U_ZERO_ERROR)))},
                        {"compact", NumberFormatter::withLocale(locale).notation(Notation::compactShort())}};
        for (auto &kind : kinds) {
            row(std::string("number.") + kind.name + "." + name, (int)values.size(), [&] {
                Hash hash;
                for (auto &value : values) { UErrorCode e = U_ZERO_ERROR; hash.add(kind.formatter.formatDecimal(value, e).toString(e)); }
                return hash.value;
            }, [&] {
                uint64_t sum = 0;
                for (auto &value : values) { UErrorCode e = U_ZERO_ERROR; sum += kind.formatter.formatDecimal(value, e).toString(e).length(); }
                return sum;
            });
        }
        row(std::string("number.create.decimal.") + name, 1, [&] {
            Hash hash; UErrorCode e = U_ZERO_ERROR;
            hash.add(NumberFormatter::withLocale(locale).formatInt(1, e).toString(e));
            return hash.value;
        }, nullptr);
        UErrorCode status = U_ZERO_ERROR;
        std::unique_ptr<PluralRules> rules(PluralRules::forLocale(locale, status));
        LocalizedNumberFormatter plain = NumberFormatter::withLocale(locale);
        row(std::string("plural.select.") + name, (int)values.size(), [&] {
            Hash hash;
            for (auto &value : values) { UErrorCode e = U_ZERO_ERROR; hash.add(rules->select(plain.formatDecimal(value, e), e)); }
            return hash.value;
        }, nullptr);
    }
}

static void dateRows() {
    std::unique_ptr<TimeZone> berlin(TimeZone::createTimeZone("Europe/Berlin"));
    for (const char *name : {"en", "de", "ar", "hi", "ja"}) {
        Locale locale(name);
        std::unique_ptr<DateFormat> formatter(DateFormat::createDateTimeInstance(DateFormat::kLong, DateFormat::kShort, locale));
        formatter->setTimeZone(*berlin);
        std::vector<UDate> moments;
        for (int i = 0; i < 1000; i++) { moments.push_back((631152000.0 + i * 1580123.0) * 1000.0); }
        row(std::string("date.pattern.long-short.") + name, (int)moments.size(), [&] {
            Hash hash;
            for (UDate moment : moments) { UnicodeString out; hash.add(formatter->format(moment, out)); }
            return hash.value;
        }, [&] {
            uint64_t sum = 0;
            for (UDate moment : moments) { UnicodeString out; sum += formatter->format(moment, out).length(); }
            return sum;
        });
        row(std::string("date.create.long-short.") + name, 1, [&] {
            Hash hash;
            std::unique_ptr<DateFormat> made(DateFormat::createDateTimeInstance(DateFormat::kLong, DateFormat::kShort, locale));
            made->setTimeZone(*berlin);
            UnicodeString out; hash.add(made->format(0.0, out));
            return hash.value;
        }, nullptr);
    }
}

int main(int argc, char **argv) {
    std::string folder = argc > 1 ? argv[1] : "Corpora";
    for (int i = 2; i < argc; i++) { filters.push_back(argv[i]); }
    collationRows(folder);
    normalizationRows(folder);
    segmentationRows(folder);
    caseRows(folder);
    numberRows();
    dateRows();
    return 0;
}

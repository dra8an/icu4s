// The ICU4C side of the benchmarks (Tests/Benchmark/method.md): the same rows, inputs and outputs as
// Sources/Benchmark/*.swift. Each row is timed twice: the bar (ICU4C as a Swift app calls it: its UTF-8 API where it
// has one, else with the conversion from and to UTF-8) and the context (its best path, on UTF-16 made ahead of time).
// The hash is of the bar's UTF-8 outputs: FNV-1a over each output's bytes, with 0xFF after each.
//     bench <corpora folder> [row prefix ...]
// Each line: the row, the nanoseconds of one operation for the bar and for the context, the hash.

#include "unicode/curramt.h"
#include "unicode/numfmt.h"
#include "unicode/parsepos.h"
#include <array>
#include <cmath>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <functional>
#include <memory>
#include <string>
#include <vector>

#include <unicode/brkiter.h>
#include <unicode/coll.h>
#include <unicode/datefmt.h>
#include <unicode/smpdtfmt.h>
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
#include <unicode/translit.h>
#include <unicode/alphaindex.h>
#include <unicode/dtitvfmt.h>
#include <unicode/gender.h>
#include <unicode/listformatter.h>
#include <unicode/locdspnm.h>
#include <unicode/msgfmt.h>
#include <unicode/measunit.h>
#include <unicode/reldatefmt.h>
#include <cmath>
#include <unicode/ubidi.h>
#include <unicode/uchar.h>
#include <unicode/ucnv.h>
#include <unicode/ucnvsel.h>
#include <unicode/ucsdet.h>
#include <unicode/uidna.h>
#include <unicode/uset.h>
#include <unicode/uspoof.h>
#include <unicode/numberrangeformatter.h>
#include <unicode/uniset.h>
#include <unicode/usearch.h>
#include <unicode/utf8.h>
#include <ctime>
#include <unicode/rbnf.h>
#include <unicode/usprep.h>
#include <unicode/utf8.h>
#include <algorithm>

using namespace icu;

static std::vector<std::string> filters;

struct Hash {
    uint64_t value = 0xcbf29ce484222325ULL;
    void add(const char *bytes, size_t count) {
        for (size_t i = 0; i < count; i++) { value = (value ^ (uint8_t)bytes[i]) * 0x100000001b3ULL; }
        value = (value ^ 0xFF) * 0x100000001b3ULL;
    }
    void add(const std::string &text) { if (getenv("BENCH_PRINT")) { printf("%s\n", text.c_str()); } add(text.data(), text.size()); }
    void add(const char *text) { add(std::string(text)); }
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

// The 5 corpora of the user's branch port/collation, from BENCH_BRANCH_CORPORA (see Text.swift).
static void branchCollationRows() {
    const char *folder = getenv("BENCH_BRANCH_CORPORA");
    if (!folder) { return; }
    UErrorCode status = U_ZERO_ERROR;
    std::unique_ptr<Collator> collator(Collator::createInstance(Locale("en"), status));
    collator->setAttribute(UCOL_NORMALIZATION_MODE, UCOL_ON, status);
    UCollator *ucol = collator->toUCollator();
    for (const char *name : {"ascii", "latin", "cjk", "paths", "thai"}) {
        std::ifstream in(std::string(folder) + "/collation-" + name + ".txt");
        std::vector<std::string> lines;
        for (std::string line; std::getline(in, line);) { if (!line.empty()) { lines.push_back(line); } }
        if (lines.empty()) { continue; }
        auto wide = utf16(lines);
        row(std::string("collation.branch.compare.") + name, (int)lines.size() - 1, [&] {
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

// Spelled-out numbers (overnight T23): the whole parts of the benchmark's numbers (below 10^15), URBNF_SPELLOUT's default
// rule set (%spellout-numbering).
static void spelloutRows() {
    auto values = benchNumbers();
    for (const char *name : {"en", "de", "ru", "ar", "hi", "ja"}) {
        UErrorCode status = U_ZERO_ERROR;
        RuleBasedNumberFormat format(URBNF_SPELLOUT, Locale(name), status);
        std::vector<int64_t> numbers;
        for (auto &value : values) { numbers.push_back(static_cast<int64_t>(fmod(atof(value.c_str()), 1e15))); }
        row(std::string("number.spellout.") + name, (int)numbers.size(), [&] {
            Hash hash;
            for (int64_t number : numbers) { UnicodeString text; format.format(number, text); hash.add(text); }
            return hash.value;
        }, [&] {
            uint64_t sum = 0;
            for (int64_t number : numbers) { UnicodeString text; format.format(number, text); sum += text.length(); }
            return sum;
        });
    }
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
                        {"compact", NumberFormatter::withLocale(locale).notation(Notation::compactShort())},
                        {"options", NumberFormatter::withLocale(locale).sign(UNUM_SIGN_ALWAYS).precision(Precision::fixedFraction(2))}};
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
        // The parsers (overnight T21): DecimalFormat in strict mode reads what the formatters wrote; the hash of the
        // value in hundredths (ten-thousandths for the percent).
        {
            UErrorCode e = U_ZERO_ERROR;
            std::unique_ptr<NumberFormat> decimalFormat(NumberFormat::createInstance(locale, e));
            std::unique_ptr<NumberFormat> percentFormat(NumberFormat::createPercentInstance(locale, e));
            std::unique_ptr<NumberFormat> currencyFormat(NumberFormat::createCurrencyInstance(locale, e));
            currencyFormat->setCurrency(u"CHF", e);
            LocalizedNumberFormatter francs = NumberFormatter::withLocale(locale).unit(CurrencyUnit(u"CHF", e));
            for (NumberFormat *f : {decimalFormat.get(), percentFormat.get(), currencyFormat.get()}) { f->setLenient(false); }
            struct Parse { const char *name; NumberFormat *format; LocalizedNumberFormatter writer; double factor; bool currency; };
            Parse parses[] = {{"decimal", decimalFormat.get(), kinds[0].formatter, 100, false},
                              {"percent", percentFormat.get(), kinds[1].formatter, 10000, false},
                              {"currency", currencyFormat.get(), francs, 100, true}};
            for (auto &parse : parses) {
                std::vector<UnicodeString> texts;
                for (auto &value : values) { UErrorCode e2 = U_ZERO_ERROR; texts.push_back(parse.writer.formatDecimal(value, e2).toString(e2)); }
                row(std::string("number.parse.") + parse.name + "." + name, (int)values.size(), [&] {
                    Hash hash;
                    for (auto &text : texts) {
                        ParsePosition position(0);
                        Formattable result;
                        if (parse.currency) {
                            std::unique_ptr<CurrencyAmount> amount(parse.format->parseCurrency(text, position));
                            if (amount) { result = amount->getNumber(); }
                        } else {
                            parse.format->parse(text, result, position);
                        }
                        if (position.getIndex() != text.length()) { hash.add(UnicodeString(u"fail")); continue; }
                        UErrorCode e2 = U_ZERO_ERROR;
                        hash.add(UnicodeString::fromUTF8(std::to_string(llround(result.getDouble(e2) * parse.factor))));
                    }
                    return hash.value;
                }, nullptr);
            }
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
        // The date parser (overnight T22): SimpleDateFormat strict (setLenient(false), the 4 leniencies off), in UTC.
        {
            std::unique_ptr<DateFormat> parser(DateFormat::createDateTimeInstance(DateFormat::kLong, DateFormat::kMedium, locale));
            parser->setTimeZone(*TimeZone::getGMT());
            parser->setLenient(false);
            UErrorCode e = U_ZERO_ERROR;
            parser->setBooleanAttribute(UDAT_PARSE_PARTIAL_LITERAL_MATCH, false, e);
            parser->setBooleanAttribute(UDAT_PARSE_MULTIPLE_PATTERNS_FOR_MATCH, false, e);
            std::vector<UnicodeString> texts;
            for (UDate moment : moments) { UnicodeString out; texts.push_back(parser->format(moment, out)); }
            row(std::string("date.parse.long-medium.") + name, (int)texts.size(), [&] {
                Hash hash;
                for (auto &text : texts) {
                    ParsePosition position(0);
                    UDate date = parser->parse(text, position);
                    hash.add(position.getIndex() == text.length() ? std::to_string((long long)llround(date / 1000)) : std::string("fail"));
                }
                return hash.value;
            }, nullptr);
        }
        row(std::string("date.create.long-short.") + name, 1, [&] {
            Hash hash;
            std::unique_ptr<DateFormat> made(DateFormat::createDateTimeInstance(DateFormat::kLong, DateFormat::kShort, locale));
            made->setTimeZone(*berlin);
            UnicodeString out; hash.add(made->format(0.0, out));
            return hash.value;
        }, nullptr);
    }
}

// The names of time zones in a pattern: z, zzzz, vvvv, VVVV in 8 zones with a formatter each, 125 moments each (as
// zoneNameRows in Swift).
static void zoneNameRows() {
    const char *zones[] = {"Europe/Berlin", "America/New_York", "America/Los_Angeles", "Asia/Kolkata", "Australia/Sydney", "America/Sao_Paulo",
                           "Africa/Cairo", "America/Indiana/Knox"};
    std::vector<UDate> moments;
    for (int i = 0; i < 125; i++) { moments.push_back((631152000.0 + i * 1580123.0) * 1000.0); }
    const char *forms[][2] = {{"short", "z"}, {"long", "zzzz"}, {"generic", "vvvv"}, {"location", "VVVV"}};
    for (auto &form : forms) {
        for (const char *name : {"en", "de", "ja"}) {
            std::vector<std::unique_ptr<SimpleDateFormat>> formatters;
            for (const char *zone : zones) {
                UErrorCode status = U_ZERO_ERROR;
                formatters.emplace_back(new SimpleDateFormat(UnicodeString(form[1]), Locale(name), status));
                formatters.back()->adoptTimeZone(TimeZone::createTimeZone(zone));
            }
            row(std::string("date.zone.") + form[0] + "." + name, 8 * 125, [&] {
                Hash hash;
                for (auto &formatter : formatters) { for (UDate moment : moments) { UnicodeString out; hash.add(formatter->format(moment, out)); } }
                return hash.value;
            }, [&] {
                uint64_t sum = 0;
                for (auto &formatter : formatters) { for (UDate moment : moments) { UnicodeString out; sum += formatter->format(moment, out).length(); } }
                return sum;
            });
        }
    }
}

// --- Bidi, properties, names, IDNA, spoof, StringPrep, transliteration, converters, selector, detection ---

static const char *corpusLocales[] = {"en", "de", "vi", "el", "ru", "ar", "he", "hi", "th", "ja", "zh", "ko"};

static void bidiRows(const std::string &folder) {
    UErrorCode status = U_ZERO_ERROR;
    UBiDi *bidi = ubidi_open();
    for (const char *locale : {"ar", "he"}) {
        std::vector<std::string> lines;
        for (auto &line : corpus(folder, locale)) { lines.push_back("Item " + line + " (code 2025) end"); }
        auto wide = utf16(lines);
        row(std::string("bidi.reorder.") + locale, (int)lines.size(), [&] {
            Hash hash; UChar out[4096];
            for (auto &line : lines) {
                UnicodeString text = fromUTF8(line); UErrorCode e = U_ZERO_ERROR;
                ubidi_setPara(bidi, text.getBuffer(), text.length(), UBIDI_LTR, nullptr, &e);
                int32_t n = ubidi_writeReordered(bidi, out, 4096, UBIDI_DO_MIRRORING, &e);
                hash.add(UnicodeString(out, n));
            }
            return hash.value;
        }, [&] {
            uint64_t sum = 0; UChar out[4096];
            for (auto &text : wide) {
                UErrorCode e = U_ZERO_ERROR;
                ubidi_setPara(bidi, text.getBuffer(), text.length(), UBIDI_LTR, nullptr, &e);
                sum += ubidi_writeReordered(bidi, out, 4096, UBIDI_DO_MIRRORING, &e);
            }
            return sum;
        });
    }
    ubidi_close(bidi);
    (void)status;
}

static std::vector<UChar32> allScalars(const std::string &folder) {
    std::vector<UChar32> out;
    for (const char *locale : corpusLocales) {
        for (auto &line : corpus(folder, locale)) {
            int32_t i = 0, n = (int32_t)line.size(); UChar32 c;
            while (i < n) { U8_NEXT(line.data(), i, n, c); out.push_back(c); }
        }
    }
    return out;
}

static void propertyRows(const std::string &folder) {
    auto scalars = allScalars(folder);
    struct P { const char *name; UProperty property; };
    P properties[] = {{"gc.trie", UCHAR_GENERAL_CATEGORY}, {"sc.ranges", UCHAR_SCRIPT}, {"blk.ranges", UCHAR_BLOCK},
        {"bc.ranges", UCHAR_BIDI_CLASS}, {"ccc.ranges", UCHAR_CANONICAL_COMBINING_CLASS}, {"lccc.ranges", UCHAR_LEAD_CANONICAL_COMBINING_CLASS},
        {"ea.ranges", UCHAR_EAST_ASIAN_WIDTH}, {"nt.ranges", UCHAR_NUMERIC_TYPE}, {"vo.ranges", UCHAR_VERTICAL_ORIENTATION},
        {"incb.ranges", UCHAR_INDIC_CONJUNCT_BREAK}, {"nfcqc.ranges", UCHAR_NFC_QUICK_CHECK}, {"nfdqc.ranges", UCHAR_NFD_QUICK_CHECK},
        {"nfkcqc.ranges", UCHAR_NFKC_QUICK_CHECK}, {"nfkdqc.ranges", UCHAR_NFKD_QUICK_CHECK}};
    for (auto &p : properties) {
        row(std::string("property.") + p.name, (int)scalars.size(), [&] {
            Hash hash;
            for (UChar32 c : scalars) { hash.add(std::to_string(u_getIntPropertyValue(c, p.property))); }
            return hash.value;
        }, nullptr);
    }
    row("property.alpha.trie", (int)scalars.size(), [&] {
        Hash hash;
        for (UChar32 c : scalars) { hash.add(u_hasBinaryProperty(c, UCHAR_ALPHABETIC) ? "1" : "0"); }
        return hash.value;
    }, nullptr);
}

static void nameRows(const std::string &folder) {
    auto all = allScalars(folder);
    std::sort(all.begin(), all.end());
    all.erase(std::unique(all.begin(), all.end()), all.end());
    std::vector<std::string> found;
    for (UChar32 c : all) { char buf[256]; UErrorCode e = U_ZERO_ERROR; int32_t n = u_charName(c, U_UNICODE_CHAR_NAME, buf, 256, &e); found.push_back(std::string(buf, std::max(n, 0))); }
    row("names.name", (int)all.size(), [&] {
        Hash hash; char buf[256];
        for (UChar32 c : all) { UErrorCode e = U_ZERO_ERROR; int32_t n = u_charName(c, U_UNICODE_CHAR_NAME, buf, 256, &e); hash.add(buf, std::max(n, 0)); }
        return hash.value;
    }, nullptr);
    row("names.scalar", (int)found.size(), [&] {
        Hash hash;
        for (auto &name : found) {
            UErrorCode e = U_ZERO_ERROR; UChar32 c = u_charFromName(U_UNICODE_CHAR_NAME, name.c_str(), &e);
            hash.add(std::to_string(U_FAILURE(e) || name.empty() ? -1 : c));
        }
        return hash.value;
    }, nullptr);
}

static std::vector<std::string> domains(const std::string &folder, const char *locale) {
    std::vector<std::string> out;
    for (auto line : corpus(folder, locale)) { std::replace(line.begin(), line.end(), ' ', '-'); out.push_back(line + ".example"); }
    return out;
}

static void idnaRows(const std::string &folder) {
    UErrorCode status = U_ZERO_ERROR;
    UIDNA *idna = uidna_openUTS46(UIDNA_CHECK_BIDI | UIDNA_CHECK_CONTEXTJ | UIDNA_NONTRANSITIONAL_TO_ASCII | UIDNA_NONTRANSITIONAL_TO_UNICODE, &status);
    for (const char *locale : {"de", "ru", "ar", "ja"}) {
        auto names = domains(folder, locale);
        std::vector<std::string> ascii;
        for (auto &name : names) {
            char out[1024]; UIDNAInfo info = UIDNA_INFO_INITIALIZER; UErrorCode e = U_ZERO_ERROR;
            int32_t n = uidna_nameToASCII_UTF8(idna, name.data(), (int32_t)name.size(), out, 1024, &info, &e);
            ascii.push_back(std::string(out, std::max(n, 0)));
        }
        row(std::string("idna.toascii.") + locale, (int)names.size(), [&] {
            Hash hash; char out[1024];
            for (auto &name : names) {
                UIDNAInfo info = UIDNA_INFO_INITIALIZER; UErrorCode e = U_ZERO_ERROR;
                int32_t n = uidna_nameToASCII_UTF8(idna, name.data(), (int32_t)name.size(), out, 1024, &info, &e);
                hash.add(out, std::max(n, 0));
            }
            return hash.value;
        }, nullptr);
        row(std::string("idna.tounicode.") + locale, (int)ascii.size(), [&] {
            Hash hash; char out[1024];
            for (auto &name : ascii) {
                UIDNAInfo info = UIDNA_INFO_INITIALIZER; UErrorCode e = U_ZERO_ERROR;
                int32_t n = uidna_nameToUnicodeUTF8(idna, name.data(), (int32_t)name.size(), out, 1024, &info, &e);
                hash.add(out, std::max(n, 0));
            }
            return hash.value;
        }, nullptr);
    }
    uidna_close(idna);
}

static void spoofRows(const std::string &folder) {
    UErrorCode status = U_ZERO_ERROR;
    USpoofChecker *spoof = uspoof_open(&status);
    for (const char *locale : {"en", "ru", "el"}) {
        auto lines = corpus(folder, locale);
        auto wide = utf16(lines);
        row(std::string("spoof.skeleton.") + locale, (int)lines.size(), [&] {
            Hash hash; char out[4096];
            for (auto &line : lines) { UErrorCode e = U_ZERO_ERROR; int32_t n = uspoof_getSkeletonUTF8(spoof, 0, line.data(), (int32_t)line.size(), out, 4096, &e); hash.add(out, std::max(n, 0)); }
            return hash.value;
        }, [&] {
            uint64_t sum = 0; UChar out[4096];
            for (auto &text : wide) { UErrorCode e = U_ZERO_ERROR; sum += uspoof_getSkeleton(spoof, 0, text.getBuffer(), text.length(), out, 4096, &e); }
            return sum;
        });
    }
    // The bidi skeleton in a left-to-right paragraph.
    for (const char *locale : {"ar", "he"}) {
        auto lines = corpus(folder, locale);
        row(std::string("spoof.bidiskeleton.") + locale, (int)lines.size(), [&] {
            Hash hash; char out[4096];
            for (auto &line : lines) { UErrorCode e = U_ZERO_ERROR; int32_t n = uspoof_getBidiSkeletonUTF8(spoof, UBIDI_LTR, line.data(), (int32_t)line.size(), out, 4096, &e); hash.add(out, std::max(n, 0)); }
            return hash.value;
        }, nullptr);
    }
    uspoof_close(spoof);
}

static void stringPrepRows(const std::string &folder) {
    UErrorCode status = U_ZERO_ERROR;
    UStringPrepProfile *nameprep = usprep_openByType(USPREP_RFC3491_NAMEPREP, &status);
    for (const char *locale : {"de", "ru", "ja"}) {
        auto lines = corpus(folder, locale);
        auto wide = utf16(lines);
        row(std::string("stringprep.nameprep.") + locale, (int)lines.size(), [&] {
            Hash hash; UChar out[4096];
            for (auto &line : lines) {
                UnicodeString text = fromUTF8(line); UErrorCode e = U_ZERO_ERROR;
                int32_t n = usprep_prepare(nameprep, text.getBuffer(), text.length(), out, 4096, USPREP_DEFAULT, nullptr, &e);
                if (U_FAILURE(e)) { hash.add("error"); } else { hash.add(UnicodeString(out, n)); }
            }
            return hash.value;
        }, [&] {
            uint64_t sum = 0; UChar out[4096];
            for (auto &text : wide) { UErrorCode e = U_ZERO_ERROR; sum += usprep_prepare(nameprep, text.getBuffer(), text.length(), out, 4096, USPREP_DEFAULT, nullptr, &e); }
            return sum;
        });
    }
    usprep_close(nameprep);
}

static void transliterationRows(const std::string &folder) {
    UErrorCode status = U_ZERO_ERROR;
    std::unique_ptr<Transliterator> toASCII(Transliterator::createInstance("Any-Latin; Latin-ASCII", UTRANS_FORWARD, status));
    for (const char *locale : {"ru", "el", "hi", "ar"}) {
        auto lines = corpus(folder, locale);
        auto wide = utf16(lines);
        row(std::string("translit.any-latin-ascii.") + locale, (int)lines.size(), [&] {
            Hash hash;
            for (auto &line : lines) { UnicodeString text = fromUTF8(line); toASCII->transliterate(text); hash.add(text); }
            return hash.value;
        }, [&] {
            uint64_t sum = 0;
            for (auto &text : wide) { UnicodeString copy(text); toASCII->transliterate(copy); sum += copy.length(); }
            return sum;
        });
    }
    row("translit.create.any-latin-ascii", 1, [&] {
        Hash hash; UErrorCode e = U_ZERO_ERROR;
        std::unique_ptr<Transliterator> made(Transliterator::createInstance("Any-Latin; Latin-ASCII", UTRANS_FORWARD, e));
        UnicodeString text = UnicodeString::fromUTF8("Москва"); made->transliterate(text); hash.add(text);
        return hash.value;
    }, nullptr);
}

static void converterRows(const std::string &folder) {
    const char *cases[][2] = {{"windows-1252", "de"}, {"Shift_JIS", "ja"}, {"EUC-KR", "ko"}, {"GB18030", "zh"}, {"Big5", "zh"},
                              {"ISO-2022-JP", "ja"}, {"UTF-16LE", "ru"}, {"ISO-8859-1", "en"}};
    for (auto &c : cases) {
        UErrorCode status = U_ZERO_ERROR;
        UConverter *converter = ucnv_open(c[0], &status);
        auto lines = corpus(folder, c[1]);
        auto wide = utf16(lines);
        std::vector<std::string> bytes;
        for (auto &text : wide) {
            char out[8192]; UErrorCode e = U_ZERO_ERROR;
            int32_t n = ucnv_fromUChars(converter, out, 8192, text.getBuffer(), text.length(), &e);
            bytes.push_back(std::string(out, std::max(n, 0)));
        }
        row(std::string("converter.encode.") + c[0], (int)lines.size(), [&] {
            Hash hash; char out[8192];
            for (auto &line : lines) { UnicodeString text = fromUTF8(line); UErrorCode e = U_ZERO_ERROR; int32_t n = ucnv_fromUChars(converter, out, 8192, text.getBuffer(), text.length(), &e); hash.add(out, std::max(n, 0)); }
            return hash.value;
        }, [&] {
            uint64_t sum = 0; char out[8192];
            for (auto &text : wide) { UErrorCode e = U_ZERO_ERROR; sum += ucnv_fromUChars(converter, out, 8192, text.getBuffer(), text.length(), &e); }
            return sum;
        });
        row(std::string("converter.decode.") + c[0], (int)bytes.size(), [&] {
            Hash hash; UChar out[8192];
            for (auto &line : bytes) { UErrorCode e = U_ZERO_ERROR; int32_t n = ucnv_toUChars(converter, out, 8192, line.data(), (int32_t)line.size(), &e); hash.add(UnicodeString(out, std::max(n, 0))); }
            return hash.value;
        }, [&] {
            uint64_t sum = 0; UChar out[8192];
            for (auto &line : bytes) { UErrorCode e = U_ZERO_ERROR; sum += ucnv_toUChars(converter, out, 8192, line.data(), (int32_t)line.size(), &e); }
            return sum;
        });
        ucnv_close(converter);
    }
}

static const char *selectorNames[] = {"UTF-8", "ISO-8859-1", "windows-1252", "windows-1251", "KOI8-R", "Shift_JIS", "EUC-KR", "GB18030",
                                      "Big5", "ISO-2022-JP", "ISO-8859-7", "windows-1256", "ISO-8859-8", "TIS-620"};

static std::string selection(UEnumeration *names) {
    std::vector<std::string> list; UErrorCode e = U_ZERO_ERROR; const char *name;
    while ((name = uenum_next(names, nullptr, &e)) != nullptr) { list.push_back(name); }
    uenum_close(names);
    std::sort(list.begin(), list.end());
    std::string out;
    for (auto &n : list) { if (!out.empty()) { out += ","; } out += n; }
    return out;
}

static void selectorRows(const std::string &folder) {
    std::vector<std::string> lines;
    for (const char *locale : corpusLocales) { for (auto &l : corpus(folder, locale)) { lines.push_back(l); } }
    auto wide = utf16(lines);
    UErrorCode status = U_ZERO_ERROR;
    UConverterSelector *selector = ucnvsel_open(selectorNames, 14, nullptr, UCNV_ROUNDTRIP_SET, &status);
    row("selector.select", (int)lines.size(), [&] {
        Hash hash;
        for (auto &line : lines) { UErrorCode e = U_ZERO_ERROR; hash.add(selection(ucnvsel_selectForUTF8(selector, line.data(), (int32_t)line.size(), &e))); }
        return hash.value;
    }, [&] {
        uint64_t sum = 0;
        for (auto &text : wide) { UErrorCode e = U_ZERO_ERROR; UEnumeration *names = ucnvsel_selectForString(selector, text.getBuffer(), text.length(), &e); sum += uenum_count(names, &e); uenum_close(names); }
        return sum;
    });
    row("selector.create", 1, [&] {
        Hash hash; UErrorCode e = U_ZERO_ERROR;
        UConverterSelector *made = ucnvsel_open(selectorNames, 14, nullptr, UCNV_ROUNDTRIP_SET, &e);
        hash.add(selection(ucnvsel_selectForUTF8(made, "abc", 3, &e)));
        ucnvsel_close(made);
        return hash.value;
    }, nullptr);
    ucnvsel_close(selector);
}

static void detectionRows(const std::string &folder) {
    const char *cases[][2] = {{"windows-1252", "de"}, {"windows-1251", "ru"}, {"Shift_JIS", "ja"}, {"EUC-KR", "ko"}, {"GB18030", "zh"},
                              {"windows-1256", "ar"}, {"ISO-8859-8", "he"}, {"ISO-8859-7", "el"}};
    std::vector<std::string> samples;
    for (auto &c : cases) {
        UErrorCode status = U_ZERO_ERROR;
        UConverter *converter = ucnv_open(c[0], &status);
        auto lines = corpus(folder, c[1]);
        for (size_t start = 0; start < lines.size(); start += 20) {
            std::string joined;
            for (size_t i = start; i < std::min(start + 20, lines.size()); i++) { if (i > start) { joined += "\n"; } joined += lines[i]; }
            UnicodeString text = fromUTF8(joined); char out[16384]; UErrorCode e = U_ZERO_ERROR;
            int32_t n = ucnv_fromUChars(converter, out, 16384, text.getBuffer(), text.length(), &e);
            samples.push_back(std::string(out, std::max(n, 0)));
        }
        ucnv_close(converter);
    }
    UErrorCode status = U_ZERO_ERROR;
    UCharsetDetector *detector = ucsdet_open(&status);
    row("detection.detect", (int)samples.size(), [&] {
        Hash hash;
        for (auto &sample : samples) {
            UErrorCode e = U_ZERO_ERROR;
            ucsdet_setText(detector, sample.data(), (int32_t)sample.size(), &e);
            const UCharsetMatch *match = ucsdet_detect(detector, &e);
            hash.add(match ? ucsdet_getName(match, &e) : "none");
        }
        return hash.value;
    }, nullptr);
    ucsdet_close(detector);
}

// --- Units, lists, display names, alphabetic index, genders, messages, more dates ---

static void unitRows() {
    auto values = benchNumbers();
    for (const char *name : {"en", "de", "ar", "ja"}) {
        using namespace number;
        struct W { const char *name; UNumberUnitWidth width; };
        for (W w : {W{"short", UNUM_UNIT_WIDTH_SHORT}, W{"long", UNUM_UNIT_WIDTH_FULL_NAME}}) {
            LocalizedNumberFormatter formatter = NumberFormatter::withLocale(Locale(name)).unit(MeasureUnit::getMeter()).unitWidth(w.width);
            row(std::string("units.meter.") + w.name + "." + name, (int)values.size(), [&] {
                Hash hash;
                for (auto &value : values) { UErrorCode e = U_ZERO_ERROR; hash.add(formatter.formatDecimal(value, e).toString(e)); }
                return hash.value;
            }, nullptr);
        }
    }
    // Meters for the usage "road" (the units of the region and their conversion).
    for (const char *name : {"en-US", "en-GB", "de"}) {
        using namespace number;
        LocalizedNumberFormatter formatter = NumberFormatter::withLocale(Locale(name)).unit(MeasureUnit::getMeter()).usage("road");
        row(std::string("units.road.") + name, (int)values.size(), [&] {
            Hash hash;
            for (auto &value : values) { UErrorCode e = U_ZERO_ERROR; hash.add(formatter.formatDecimal(value, e).toString(e)); }
            return hash.value;
        }, nullptr);
    }
}

static void listRows(const std::string &folder) {
    for (const char *name : {"en", "de", "ar", "ja"}) {
        auto words = corpus(folder, name);
        UErrorCode status = U_ZERO_ERROR;
        std::unique_ptr<ListFormatter> formatter(ListFormatter::createInstance(Locale(name), ULISTFMT_TYPE_AND, ULISTFMT_WIDTH_WIDE, status));
        for (int size : {3, 5}) {
            std::vector<std::vector<std::string>> lists;
            for (size_t start = 0; start + size < words.size(); start += size) { lists.push_back(std::vector<std::string>(words.begin() + start, words.begin() + start + size)); }
            row(std::string("list.and") + std::to_string(size) + "." + name, (int)lists.size(), [&] {
                Hash hash;
                for (auto &list : lists) {
                    UnicodeString items[5];
                    for (int i = 0; i < size; i++) { items[i] = fromUTF8(list[i]); }
                    UnicodeString out; UErrorCode e = U_ZERO_ERROR;
                    hash.add(formatter->format(items, size, out, e));
                }
                return hash.value;
            }, nullptr);
        }
    }
}

static void displayNameRows() {
    std::vector<std::string> ids;
    for (const char *language : {"en", "de", "fr", "zh_Hant", "ja", "ar", "sr_Latn", "pt", "es", "hi"}) {
        for (const char *region : {"", "_US", "_AT", "_TW", "_BR", "_419"}) { ids.push_back(std::string(language) + region); }
    }
    for (const char *name : {"en", "de", "ja", "ar"}) {
        std::unique_ptr<LocaleDisplayNames> names(LocaleDisplayNames::createInstance(Locale(name)));
        row(std::string("names.locale.") + name, (int)ids.size(), [&] {
            Hash hash;
            for (auto &id : ids) { UnicodeString out; hash.add(names->localeDisplayName(id.c_str(), out)); }
            return hash.value;
        }, nullptr);
    }
}

static void alphabeticIndexRows(const std::string &folder) {
    for (const char *name : {"en", "de", "ru", "ja", "zh"}) {
        UErrorCode status = U_ZERO_ERROR;
        AlphabeticIndex index(Locale(name), status);
        std::unique_ptr<AlphabeticIndex::ImmutableIndex> immutable(index.buildImmutableIndex(status));
        auto names = corpus(folder, name);
        row(std::string("alphaindex.bucket.") + name, (int)names.size(), [&] {
            Hash hash;
            for (auto &n : names) {
                UErrorCode e = U_ZERO_ERROR;
                int32_t bucket = immutable->getBucketIndex(fromUTF8(n), e);
                hash.add(immutable->getBucket(bucket)->getLabel());
            }
            return hash.value;
        }, nullptr);
    }
}

static void genderRows() {
    std::vector<std::vector<UGender>> lists = {{UGENDER_MALE}, {UGENDER_FEMALE}, {UGENDER_OTHER}, {UGENDER_MALE, UGENDER_MALE},
        {UGENDER_FEMALE, UGENDER_FEMALE}, {UGENDER_MALE, UGENDER_FEMALE}, {UGENDER_FEMALE, UGENDER_OTHER},
        {UGENDER_MALE, UGENDER_MALE, UGENDER_FEMALE}, {UGENDER_FEMALE, UGENDER_FEMALE, UGENDER_FEMALE}};
    const char *words[] = {"male", "female", "other"};
    for (const char *name : {"en", "fr", "ar", "he"}) {
        UErrorCode status = U_ZERO_ERROR;
        const GenderInfo *info = GenderInfo::getInstance(Locale(name), status);
        row(std::string("gender.list.") + name, (int)lists.size(), [&] {
            Hash hash;
            for (auto &list : lists) { UErrorCode e = U_ZERO_ERROR; hash.add(words[info->getListGender(list.data(), (int32_t)list.size(), e)]); }
            return hash.value;
        }, nullptr);
    }
}

static void messageRows() {
    for (const char *name : {"en", "de", "ru", "ar"}) {
        UErrorCode status = U_ZERO_ERROR;
        MessageFormat message(UnicodeString::fromUTF8("{count, plural, one {# file} other {# files}} in {folder}"), Locale(name), status);
        UnicodeString names[] = {"count", "folder"};
        row(std::string("message.plural.") + name, 1000, [&] {
            Hash hash;
            for (int count = 0; count < 1000; count++) {
                Formattable args[] = {Formattable((int32_t)count), Formattable("Pictures")};
                UnicodeString out; UErrorCode e = U_ZERO_ERROR;
                message.format(names, args, 2, out, e);
                hash.add(out);
            }
            return hash.value;
        }, nullptr);
    }
}

static void moreDateRows() {
    std::unique_ptr<TimeZone> berlin(TimeZone::createTimeZone("Europe/Berlin")), gmt(TimeZone::createTimeZone("GMT"));
    std::vector<UDate> moments, days;
    for (int i = 0; i < 1000; i++) {
        double seconds = 631152000.0 + i * 1580123.0;
        moments.push_back(seconds * 1000.0);
        days.push_back(std::floor(seconds / 86400.0) * 86400000.0);
    }
    for (const char *name : {"en", "de", "ar", "ja"}) {
        Locale locale(name);
        UErrorCode status = U_ZERO_ERROR;
        std::unique_ptr<DateFormat> skeleton(DateFormat::createInstanceForSkeleton(UnicodeString("yMMMd"), locale, status));
        skeleton->setTimeZone(*berlin);
        row(std::string("date.skeleton.yMMMd.") + name, (int)moments.size(), [&] {
            Hash hash;
            for (UDate moment : moments) { UnicodeString out; hash.add(skeleton->format(moment, out)); }
            return hash.value;
        }, nullptr);
        std::unique_ptr<DateIntervalFormat> interval(DateIntervalFormat::createInstance(UnicodeString("yMMMd"), locale, status));
        interval->setTimeZone(*gmt);
        row(std::string("date.interval.yMMMd.") + name, (int)days.size() - 1, [&] {
            Hash hash;
            for (size_t i = 0; i + 1 < days.size(); i++) {
                DateInterval range(days[i], days[i + 1]); UnicodeString out; FieldPosition position(FieldPosition::DONT_CARE); UErrorCode e = U_ZERO_ERROR;
                hash.add(interval->format(&range, out, position, e));
            }
            return hash.value;
        }, nullptr);
        RelativeDateTimeFormatter relative(locale, status);
        row(std::string("relative.day.auto.") + name, 101, [&] {
            Hash hash;
            for (int offset = -50; offset <= 50; offset++) {
                UnicodeString out; UErrorCode e = U_ZERO_ERROR;
                // As ICU4X (and icu4s): a single digit with numeric auto takes the locale's word where it has one.
                if (offset >= -9 && offset <= 9) { relative.format((double)offset, UDAT_REL_UNIT_DAY, out, e); }
                else { relative.formatNumeric((double)offset, UDAT_REL_UNIT_DAY, out, e); }
                hash.add(out);
            }
            return hash.value;
        }, nullptr);
    }
    for (const char *calendar : {"hebrew", "japanese", "chinese"}) {
        for (const char *name : {"en", "ja"}) {
            Locale locale((std::string(name) + "@calendar=" + calendar).c_str());
            std::unique_ptr<DateFormat> formatter(DateFormat::createDateInstance(DateFormat::kLong, locale));
            formatter->setTimeZone(*berlin);
            row(std::string("date.calendar.") + calendar + "." + name, (int)moments.size(), [&] {
                Hash hash;
                for (UDate moment : moments) { UnicodeString out; hash.add(formatter->format(moment, out)); }
                return hash.value;
            }, nullptr);
        }
    }
}

// --- The Hebrew calendar's conversions (overnight T33): the days of the Swift side (Others.swift, hebrewDays). ---

static std::vector<int64_t> hebrewDays(bool far) {
    std::vector<int64_t> days;
    uint64_t x = 241;
    for (int i = 0; i < 10000; i++) {
        if (!far) { days.push_back(700000 + (int64_t)i * 37); continue; }
        x = x * 6364136223846793005ULL + 1442695040888963407ULL;
        days.push_back((int64_t)(x >> 33) % 730000001 - 365000000);
    }
    return days;
}

static void hebrewRows() {
    UErrorCode status = U_ZERO_ERROR;
    std::unique_ptr<Calendar> calendar(Calendar::createInstance(TimeZone::getGMT()->clone(), Locale("en@calendar=hebrew"), status));
    for (bool far : {false, true}) {
        std::string name = far ? "far." : "";
        auto days = hebrewDays(far);
        row("calendar.hebrew." + name + "fromRataDie", (int)days.size(), [&] {
            uint64_t hash = 0;
            for (int64_t day : days) {
                UErrorCode e = U_ZERO_ERROR;
                calendar->setTime((double)(day - 719163) * 86400000.0, e);
                int64_t value = (int64_t)calendar->get(UCAL_EXTENDED_YEAR, e) * 10000 + (calendar->get(UCAL_MONTH, e) + 1) * 100 + calendar->get(UCAL_DATE, e);
                hash += (uint64_t)value;
            }
            return hash;
        }, nullptr);
        std::vector<std::array<int32_t, 3>> fields;
        for (int64_t day : days) {
            UErrorCode e = U_ZERO_ERROR;
            calendar->setTime((double)(day - 719163) * 86400000.0, e);
            fields.push_back({calendar->get(UCAL_EXTENDED_YEAR, e), calendar->get(UCAL_MONTH, e), calendar->get(UCAL_DATE, e)});
        }
        row("calendar.hebrew." + name + "toRataDie", (int)fields.size(), [&] {
            uint64_t hash = 0;
            for (auto &f : fields) {
                UErrorCode e = U_ZERO_ERROR;
                calendar->clear();
                calendar->set(UCAL_EXTENDED_YEAR, f[0]);
                calendar->set(UCAL_MONTH, f[1]);
                calendar->set(UCAL_DATE, f[2]);
                hash += (uint64_t)((int64_t)std::floor(calendar->getTime(e) / 86400000.0) + 719163);
            }
            return hash;
        }, nullptr);
    }
}

static void gregorianRows() {
    UErrorCode status = U_ZERO_ERROR;
    std::unique_ptr<Calendar> calendar(Calendar::createInstance(TimeZone::getGMT()->clone(), Locale("en@calendar=gregorian"), status));
    auto days = hebrewDays(false);
    row("calendar.gregorian.fromRataDie", (int)days.size(), [&] {
        uint64_t hash = 0;
        for (int64_t day : days) {
            UErrorCode e = U_ZERO_ERROR;
            calendar->setTime((double)(day - 719163) * 86400000.0, e);
            hash += (uint64_t)((int64_t)calendar->get(UCAL_EXTENDED_YEAR, e) * 10000 + (calendar->get(UCAL_MONTH, e) + 1) * 100 + calendar->get(UCAL_DATE, e));
        }
        return hash;
    }, nullptr);
    std::vector<std::array<int32_t, 3>> fields;
    for (int64_t day : days) {
        UErrorCode e = U_ZERO_ERROR;
        calendar->setTime((double)(day - 719163) * 86400000.0, e);
        fields.push_back({calendar->get(UCAL_EXTENDED_YEAR, e), calendar->get(UCAL_MONTH, e), calendar->get(UCAL_DATE, e)});
    }
    row("calendar.gregorian.toRataDie", (int)fields.size(), [&] {
        uint64_t hash = 0;
        for (auto &f : fields) {
            UErrorCode e = U_ZERO_ERROR;
            calendar->clear();
            calendar->set(UCAL_EXTENDED_YEAR, f[0]);
            calendar->set(UCAL_MONTH, f[1]);
            calendar->set(UCAL_DATE, f[2]);
            hash += (uint64_t)((int64_t)std::floor(calendar->getTime(e) / 86400000.0) + 719163);
        }
        return hash;
    }, nullptr);
}

// --- The components that had no rows (S2): number ranges, UnicodeSet, code names, collation search, relative date styles ---

static void numberRangeRows() {
    auto values = benchNumbers();
    for (const char *name : {"en", "de", "ar", "ja"}) {
        using namespace number;
        LocalizedNumberRangeFormatter formatter = NumberRangeFormatter::withLocale(Locale(name));
        row(std::string("number.range.") + name, (int)values.size() - 1, [&] {
            Hash hash;
            for (size_t i = 0; i + 1 < values.size(); i++) {
                UErrorCode e = U_ZERO_ERROR;
                Formattable a(StringPiece(values[i]), e), b(StringPiece(values[i + 1]), e);
                hash.add(formatter.formatFormattableRange(a, b, e).toString(e));
            }
            return hash.value;
        }, nullptr);
    }
}

static const char *setPatterns[] = {"[[:Greek:]&[:Lu:]]", "[\\p{L}-[a-z]]", "[[:Han:][:Hiragana:][:Katakana:]]", "[a-zα-ω\\u0400-\\u04FF]", "[^[:Cc:][:Zs:]]"};

static void unicodeSetRows(const std::string &folder) {
    row("unicodeset.parse", 5, [&] {
        Hash hash;
        for (const char *pattern : setPatterns) {
            UErrorCode e = U_ZERO_ERROR;
            UnicodeSet set(UnicodeString::fromUTF8(pattern), e);
            hash.add(U_FAILURE(e) ? std::string("-1") : std::to_string(set.size()));
        }
        return hash.value;
    }, nullptr);
    UErrorCode status = U_ZERO_ERROR;
    UnicodeSet letters(UnicodeString(u"[[:L:]-[:Latin:]]"), status);
    letters.freeze();
    for (const char *name : {"en", "ru", "ja"}) {
        auto lines = corpus(folder, name);
        row(std::string("unicodeset.contains.") + name, (int)lines.size(), [&] {
            Hash hash;
            for (auto &line : lines) {
                int count = 0;
                int32_t i = 0, n = (int32_t)line.size();
                const uint8_t *bytes = (const uint8_t *)line.data();
                while (i < n) { UChar32 c; U8_NEXT(bytes, i, n, c); if (letters.contains(c)) { count++; } }
                hash.add(std::to_string(count));
            }
            return hash.value;
        }, nullptr);
    }
}

static const char *languageCodes[] = {"en", "de", "fr", "ja", "zh", "ar", "ru", "pt", "es", "hi", "sw", "yue", "nds", "gsw", "haw", "tlh"};
static const char *regionCodes[] = {"US", "DE", "JP", "FR", "BR", "IN", "CN", "RU", "EG", "419", "001", "150", "GB", "TW", "HK", "ZA"};
static const char *scriptCodes[] = {"Latn", "Cyrl", "Arab", "Hans", "Hant", "Jpan", "Deva", "Grek", "Hebr", "Thai", "Kore", "Ethi"};

static void codeNameRows() {
    for (const char *name : {"en", "de", "ja", "ar"}) {
        std::unique_ptr<LocaleDisplayNames> names(LocaleDisplayNames::createInstance(Locale(name)));
        row(std::string("names.codes.") + name, 16 + 16 + 12, [&] {
            Hash hash; UnicodeString out;
            for (const char *code : languageCodes) { names->languageDisplayName(code, out); hash.add(out); }
            for (const char *code : regionCodes) { names->regionDisplayName(code, out); hash.add(out); }
            for (const char *code : scriptCodes) { names->scriptDisplayName(code, out); hash.add(out); }
            return hash.value;
        }, nullptr);
    }
}

// The text searched for in each line: the third and fourth code points of the next line (as searchPatterns in Swift).
static std::vector<std::string> searchPatterns(const std::vector<std::string> &lines) {
    std::vector<std::string> out;
    for (size_t k = 0; k < lines.size(); k++) {
        const std::string &next = lines[(k + 1) % lines.size()];
        std::vector<int32_t> starts;
        int32_t i = 0, n = (int32_t)next.size();
        const uint8_t *bytes = (const uint8_t *)next.data();
        while (i < n) { starts.push_back(i); UChar32 c; U8_NEXT(bytes, i, n, c); }
        starts.push_back(n);
        out.push_back(starts.size() >= 5 ? next.substr(starts[2], starts[4] - starts[2]) : std::string("a"));
    }
    return out;
}

static void collationSearchRows(const std::string &folder) {
    for (const char *name : {"en", "de", "ru"}) {
        auto lines = corpus(folder, name);
        auto patterns = searchPatterns(lines);
        UErrorCode status = U_ZERO_ERROR;
        UCollator *collator = ucol_open(name, &status);
        ucol_setStrength(collator, UCOL_PRIMARY);
        UnicodeString first = UnicodeString::fromUTF8(lines[0]), firstPattern = UnicodeString::fromUTF8(patterns[0]);
        UStringSearch *search = usearch_openFromCollator(firstPattern.getBuffer(), firstPattern.length(), first.getBuffer(), first.length(), collator, nullptr, &status);
        row(std::string("collation.search.") + name, (int)lines.size(), [&] {
            Hash hash;
            for (size_t k = 0; k < lines.size(); k++) {
                UErrorCode e = U_ZERO_ERROR;
                UnicodeString text = UnicodeString::fromUTF8(lines[k]), pattern = UnicodeString::fromUTF8(patterns[k]);
                usearch_setText(search, text.getBuffer(), text.length(), &e);
                usearch_setPattern(search, pattern.getBuffer(), pattern.length(), &e);
                int32_t at = usearch_first(search, &e);
                if (at == USEARCH_DONE || U_FAILURE(e)) { hash.add("-"); } else { hash.add(UnicodeString(text, at, usearch_getMatchedLength(search))); }
            }
            return hash.value;
        }, nullptr);
        usearch_close(search);
        ucol_close(collator);
    }
}

// Numbers written by rules: NumberFormat of a locale whose numbering system has no digits (RuleBasedNumberFormat).
static void ruleNumberRows() {
    auto values = benchNumbers();
    const char *kinds[][2] = {{"zh-hant", "zh@numbers=hant"}, {"en-armn", "en@numbers=armn"}, {"ja-jpan", "ja@numbers=jpan"}};
    for (auto &kind : kinds) {
        UErrorCode status = U_ZERO_ERROR;
        std::unique_ptr<NumberFormat> format(NumberFormat::createInstance(Locale(kind[1]), status));
        row(std::string("number.rule.") + kind[0], (int)values.size(), [&] {
            Hash hash;
            for (auto &value : values) {
                UErrorCode e = U_ZERO_ERROR;
                Formattable number(StringPiece(value), e);
                UnicodeString out;
                FieldPosition position;
                format->format(number, out, position, e);
                hash.add(out);
            }
            return hash.value;
        }, nullptr);
    }
}

// Unit identifiers read and written in their canonical form.
static void unitIdentifierRows() {
    const char *identifiers[] = {"meter", "kilometer-per-hour", "square-meter", "meter-per-square-second", "meter-kilogram-per-square-second", "cubic-centimeter", "liter-per-100-kilometer", "milligram-ofglucose-per-deciliter", "pound-force-foot", "kilowatt-hour-per-100-kilometer", "per-second", "megabyte", "square-kilometer-per-hour", "joule-per-kelvin", "mile-per-gallon-imperial", "nanosecond"};
    row("units.identifier", (int)(sizeof(identifiers) / sizeof(identifiers[0])), [&] {
        Hash hash;
        for (auto identifier : identifiers) {
            UErrorCode e = U_ZERO_ERROR;
            MeasureUnit unit = MeasureUnit::forIdentifier(identifier, e);
            hash.add(U_SUCCESS(e) ? UnicodeString(unit.getIdentifier()) : UnicodeString(u"-"));
        }
        return hash.value;
    }, nullptr);
}

static void relativeDateStyleRows() {
    // Today at noon (UTC), and 3 days before and after (as the Swift side): the relative styles compare with the real today.
    double noon = std::floor((double)time(nullptr) / 86400) * 86400 + 43200;
    for (const char *name : {"en", "de", "ja"}) {
        std::unique_ptr<DateFormat> format(DateFormat::createDateTimeInstance(DateFormat::kLongRelative, DateFormat::kShort, Locale(name)));
        format->adoptTimeZone(TimeZone::createTimeZone(u"GMT"));
        row(std::string("date.relative.") + name, 7, [&] {
            Hash hash;
            for (int d = -3; d <= 3; d++) { UnicodeString out; format->format((noon + d * 86400.0) * 1000.0, out); hash.add(out); }
            return hash.value;
        }, nullptr);
    }
}

int main(int argc, char **argv) {
    std::string folder = argc > 1 ? argv[1] : "Corpora";
    for (int i = 2; i < argc; i++) { filters.push_back(argv[i]); }
    collationRows(folder);
    branchCollationRows();
    normalizationRows(folder);
    segmentationRows(folder);
    caseRows(folder);
    numberRows();
    spelloutRows();
    dateRows();
    zoneNameRows();
    bidiRows(folder);
    propertyRows(folder);
    nameRows(folder);
    idnaRows(folder);
    spoofRows(folder);
    stringPrepRows(folder);
    transliterationRows(folder);
    converterRows(folder);
    selectorRows(folder);
    detectionRows(folder);
    unitRows();
    listRows(folder);
    displayNameRows();
    alphabeticIndexRows(folder);
    genderRows();
    messageRows();
    moreDateRows();
    hebrewRows();
    gregorianRows();
    numberRangeRows();
    unicodeSetRows(folder);
    codeNameRows();
    collationSearchRows(folder);
    relativeDateStyleRows();
    ruleNumberRows();
    unitIdentifierRows();
    return 0;
}

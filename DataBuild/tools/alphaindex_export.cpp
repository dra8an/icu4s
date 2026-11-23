// The buckets of ICU4C's AlphabeticIndex for each locale, for the data build (DataBuild/kind_alphaindex.py). Decision
// 136. ICU4C keeps the full bucket list (with the invisible buckets and their lower boundaries) private, so this tool
// runs the same steps as ICU4C 80's alphaindex.cpp (init, addChineseIndexCharacters, addIndexExemplars, initLabels,
// createBucketList; the code follows it closely, with ICU4C's own classes and its @internal collator functions), and
// the comparison (Scripts/verify-icu4c.sh alphaindex) checks the result against ICU4C's real AlphabeticIndex.
//
// With the argument "english", the labels of English are added to each locale's (decision 155).
//
// Standard input: one locale on each line. Output for each locale: lines "<locale>\tL\t<label>\t<type>" for the visible
// buckets (type: 0 normal, 1 underflow, 2 inflow, 3 overflow) and "<locale>\tB\t<lower boundary>\t<display index>\t<key>"
// for all buckets, in order; labels and boundaries as hexadecimal UTF-16 code units separated by "."; key: the sort key
// of the lower boundary at primary strength (hexadecimal bytes), by which the module finds the bucket of a name.

#include <cstdio>
#include <cstring>
#include <memory>
#include <string>
#include <vector>
#include <algorithm>

#include "unicode/alphaindex.h"
#include "unicode/coll.h"
#include "unicode/tblcoll.h"
#include "unicode/normalizer2.h"
#include "unicode/ulocdata.h"
#include "unicode/uniset.h"
#include "unicode/usetiter.h"
#include "unicode/uchar.h"
#include "unicode/ustring.h"
#include "uvectr64.h"   // ICU4C's internal header (common/ of its sources), for internalGetCEs

using namespace icu;

static const char16_t BASE[1] = {0xFDD0};

struct Bucket {
    UnicodeString label, lowerBoundary;
    int type;
    int display = -1;      // the index of the display bucket in the list, -1: itself
    int displayIndex = -1;
};

static std::string hex(const UnicodeString &s) {
    std::string out;
    char b[8];
    for (int32_t i = 0; i < s.length(); i++) { snprintf(b, sizeof(b), "%s%X", i ? "." : "", s.charAt(i)); out += b; }
    return out;
}

static UnicodeString separated(const UnicodeString &item) {
    UnicodeString result;
    if (item.length() == 0) { return result; }
    int32_t i = 0;
    for (;;) {
        UChar32 cp = item.char32At(i);
        result.append(cp);
        i = item.moveIndex32(i, 1);
        if (i >= item.length()) { break; }
        result.append(static_cast<char16_t>(0x034F));
    }
    return result;
}

static UnicodeString fixLabel(const UnicodeString &current) {
    if (!current.startsWith(BASE, 1)) { return current; }
    char16_t rest = current.charAt(1);
    if (0x2800 < rest && rest <= 0x28FF) {
        int32_t count = rest - 0x2800;
        UnicodeString temp(static_cast<char16_t>(0x30 + count % 10));
        if (count >= 10) {
            count /= 10;
            temp.insert(0, static_cast<char16_t>(0x30 + count % 10));
            if (count >= 10) { count /= 10; temp.insert(0, static_cast<char16_t>(0x30 + count)); }
        }
        return temp.append(static_cast<char16_t>(0x5283));
    }
    return UnicodeString(current, 1);
}

static bool hasMultiplePrimaryWeights(const RuleBasedCollator &coll, uint32_t variableTop, const UnicodeString &s) {
    UErrorCode errorCode = U_ZERO_ERROR;
    UVector64 ces(errorCode);
    coll.internalGetCEs(s, ces, errorCode);
    bool seenPrimary = false;
    for (int32_t i = 0; i < ces.size(); ++i) {
        uint32_t p = static_cast<uint32_t>(ces.elementAti(i) >> 32);
        if (p > variableTop) {
            if (seenPrimary) { return true; }
            seenPrimary = true;
        }
    }
    return false;
}

static bool better(const Normalizer2 &nfkd, const UnicodeString &one, const UnicodeString &other) {
    UErrorCode status = U_ZERO_ERROR;
    UnicodeString n1 = nfkd.normalize(one, status), n2 = nfkd.normalize(other, status);
    int32_t result = n1.countChar32() - n2.countChar32();
    if (result != 0) { return result < 0; }
    result = n1.compareCodePointOrder(n2);
    if (result != 0) { return result < 0; }
    return one.compareCodePointOrder(other) < 0;
}

// ICU4C's addIndexExemplars: the index exemplars of a locale, else ones made from its standard exemplars, uppercased
// for the locale. Also ICU4C's addLabels(locale), which adds them for another locale (decision 155: English).
static void addIndexExemplars(const Locale &locale, UnicodeSet &initial) {
    UErrorCode e = U_ZERO_ERROR;
    ULocaleData *uld = ulocdata_open(locale.getName(), &e);
    UnicodeSet exemplars;
    ulocdata_getExemplarSet(uld, exemplars.toUSet(), 0, ULOCDATA_ES_INDEX, &e);
    if (U_SUCCESS(e)) {
        initial.addAll(exemplars);
    } else {
        e = U_ZERO_ERROR;
        ulocdata_getExemplarSet(uld, exemplars.toUSet(), 0, ULOCDATA_ES_STANDARD, &e);
        if (U_SUCCESS(e)) {
            if (exemplars.containsSome(0x61, 0x7A) || exemplars.isEmpty()) { exemplars.add(0x61, 0x7A); }
            if (exemplars.containsSome(0xAC00, 0xD7A3)) {
                exemplars.remove(0xAC00, 0xD7A3).add(0xAC00).add(0xB098).add(0xB2E4).add(0xB77C).add(0xB9C8).add(0xBC14).add(0xC0AC)
                    .add(0xC544).add(0xC790).add(0xCC28).add(0xCE74).add(0xD0C0).add(0xD30C).add(0xD558);
            }
            if (exemplars.containsSome(0x1200, 0x137F)) {
                UErrorCode e2 = U_ZERO_ERROR;
                UnicodeSet ethiopic(UnicodeString(u"[ሀለሐመሠረሰሸቀቈቐቘበቨተቸኀኈነኘአከኰኸዀወዐዘዠየደዸጀገጐጘጠጨጰጸፀፈፐፘ]"), e2);
                ethiopic.retainAll(exemplars);
                exemplars.remove(u'ሀ', 0x137F).addAll(ethiopic);
            }
            UnicodeSetIterator ei(exemplars);
            while (ei.next()) { UnicodeString upper = ei.getString(); upper.toUpper(locale); initial.add(upper); }
        }
    }
    ulocdata_close(uld);
}

static void run(const char *name, bool english) {
    UErrorCode status = U_ZERO_ERROR;
    // ICU4C's form of the identifier, as the other oracles give it ("no_NO_NY" is not a language tag).
    std::string icuName = strcmp(name, "und") == 0 ? "root" : name;
    for (char &c : icuName) { if (c == '-') { c = '_'; } }
    Locale locale(icuName.c_str());
    std::unique_ptr<RuleBasedCollator> collator(dynamic_cast<RuleBasedCollator *>(Collator::createInstance(locale, status)));
    std::unique_ptr<RuleBasedCollator> primary(collator->clone());
    primary->setAttribute(UCOL_STRENGTH, UCOL_PRIMARY, status);
    auto compare = [&](const UnicodeString &a, const UnicodeString &b) { UErrorCode e = U_ZERO_ERROR; return primary->compare(a, b, e); };
    // firstStringsInScript, sorted, without the ones equal to "".
    UnicodeSet set;
    primary->internalAddContractions(0xFDD1, set, status);
    std::vector<UnicodeString> firstChars;
    UnicodeSetIterator it(set);
    while (it.next()) {
        const UnicodeString &boundary = it.getString();
        if ((U_GET_GC_MASK(boundary.char32At(1)) & (U_GC_L_MASK | U_GC_CN_MASK)) == 0) { continue; }
        firstChars.push_back(boundary);
    }
    std::stable_sort(firstChars.begin(), firstChars.end(), [&](const UnicodeString &a, const UnicodeString &b) { return compare(a, b) < 0; });
    while (!firstChars.empty() && compare(firstChars[0], UnicodeString()) == UCOL_EQUAL) { firstChars.erase(firstChars.begin()); }
    // The initial labels: the Chinese index characters of the tailoring, else the index exemplars of the locale.
    UnicodeSet initial;
    UnicodeSet contractions;
    primary->internalAddContractions(BASE[0], contractions, status);
    if (!contractions.isEmpty()) {
        initial.addAll(contractions);
        UnicodeSetIterator ci(contractions);
        while (ci.next()) {
            const UnicodeString &s = ci.getString();
            char16_t c = s.charAt(s.length() - 1);
            if (0x41 <= c && c <= 0x5A) { initial.add(0x41, 0x5A); break; }
        }
    } else {
        addIndexExemplars(locale, initial);
    }
    if (english) { addIndexExemplars(Locale::getEnglish(), initial); }
    // initLabels.
    UErrorCode e = U_ZERO_ERROR;
    const Normalizer2 *nfkd = Normalizer2::getNFKDInstance(e);
    std::vector<UnicodeString> labels;
    const UnicodeString &firstScriptBoundary = firstChars.front();
    const UnicodeString &overflowBoundary = firstChars.back();
    UnicodeSetIterator li(initial);
    while (li.next()) {
        UnicodeString item = li.getString();
        bool checkDistinct;
        int32_t length = item.length();
        if (!item.hasMoreChar32Than(0, length, 1)) {
            checkDistinct = false;
        } else if (item.charAt(length - 1) == 0x2A && item.charAt(length - 2) != 0x2A) {
            item = UnicodeString(item, 0, length - 1);
            checkDistinct = false;
        } else {
            checkDistinct = true;
        }
        if (compare(item, firstScriptBoundary) < 0) {
        } else if (compare(item, overflowBoundary) >= 0) {
        } else if (checkDistinct && compare(item, separated(item)) == 0) {
        } else {
            // binarySearch
            int32_t start = 0, limit = (int32_t)labels.size(), found = -1;
            while (start < limit) {
                int32_t i = (start + limit) / 2;
                int32_t c = compare(item, labels[i]);
                if (c == 0) { found = i; break; }
                if (c < 0) { limit = i; } else { start = i + 1; }
            }
            if (found < 0) {
                labels.insert(labels.begin() + start, item);
            } else if (better(*nfkd, item, labels[found])) {
                labels[found] = item;
            }
        }
    }
    int32_t maxLabelCount = 99;
    int32_t size = (int32_t)labels.size() - 1;
    if (size > maxLabelCount) {
        int32_t count = 0, old = -1;
        for (size_t i = 0; i < labels.size();) {
            ++count;
            int32_t bump = count * maxLabelCount / size;
            if (bump == old) { labels.erase(labels.begin() + i); } else { old = bump; ++i; }
        }
    }
    // createBucketList.
    uint32_t variableTop = 0;
    if (primary->getAttribute(UCOL_ALTERNATE_HANDLING, status) == UCOL_SHIFTED) { variableTop = primary->getVariableTop(status); }
    UnicodeString ellipsis(static_cast<char16_t>(0x2026));
    std::vector<Bucket> buckets;
    buckets.push_back({ellipsis, UnicodeString(), 1});
    bool hasInvisible = false, hasPinyin = false;
    int ascii[26], pinyin[26];
    for (int i = 0; i < 26; i++) { ascii[i] = pinyin[i] = -1; }
    int32_t scriptIndex = -1;
    UnicodeString scriptUpperBoundary;
    for (size_t i = 0; i < labels.size(); ++i) {
        const UnicodeString &current = labels[i];
        if (compare(current, scriptUpperBoundary) >= 0) {
            UnicodeString inflowBoundary = scriptUpperBoundary;
            bool skippedScript = false;
            for (;;) {
                scriptUpperBoundary = firstChars[++scriptIndex];
                if (compare(current, scriptUpperBoundary) < 0) { break; }
                skippedScript = true;
            }
            if (skippedScript && buckets.size() > 1) { buckets.push_back({ellipsis, inflowBoundary, 2}); }
        }
        buckets.push_back({fixLabel(current), current, 0});
        char16_t c;
        if (current.length() == 1 && 0x41 <= (c = current.charAt(0)) && c <= 0x5A) {
            ascii[c - 0x41] = (int)buckets.size() - 1;
        } else if (current.length() == 2 && current.startsWith(BASE, 1) && 0x41 <= (c = current.charAt(1)) && c <= 0x5A) {
            pinyin[c - 0x41] = (int)buckets.size() - 1;
            hasPinyin = true;
        }
        if (!current.startsWith(BASE, 1) && hasMultiplePrimaryWeights(*primary, variableTop, current) && current.charAt(current.length() - 1) != 0xFFFF) {
            for (int j = (int)buckets.size() - 2;; --j) {
                Bucket &single = buckets[j];
                if (single.type != 0) { break; }
                if (single.display < 0 && !hasMultiplePrimaryWeights(*primary, variableTop, single.lowerBoundary)) {
                    Bucket invisible{UnicodeString(), UnicodeString(current).append(static_cast<char16_t>(0xFFFF)), 0};
                    invisible.display = j;
                    buckets.push_back(invisible);
                    hasInvisible = true;
                    break;
                }
            }
        }
    }
    if (buckets.size() > 1) {
        buckets.push_back({ellipsis, scriptUpperBoundary, 3});
        if (hasPinyin) {
            int asciiBucket = -1;
            for (int i = 0; i < 26; ++i) {
                if (ascii[i] >= 0) { asciiBucket = ascii[i]; }
                if (pinyin[i] >= 0 && asciiBucket >= 0) { buckets[pinyin[i]].display = asciiBucket; hasInvisible = true; }
            }
        }
        if (hasInvisible) {
            int i = (int)buckets.size() - 1;
            int next = i;
            while (--i > 0) {
                if (buckets[i].display >= 0) { continue; }
                if (buckets[i].type == 2 && buckets[next].type != 0) { buckets[i].display = next; continue; }
                next = i;
            }
        }
    }
    int displayIndex = 0;
    for (Bucket &bucket : buckets) { if (bucket.display < 0) { bucket.displayIndex = displayIndex++; } }
    for (Bucket &bucket : buckets) {
        if (bucket.display >= 0) {
            int target = bucket.display;
            while (buckets[target].display >= 0) { target = buckets[target].display; }
            bucket.displayIndex = buckets[target].displayIndex;
        }
    }
    for (Bucket &bucket : buckets) {
        if (bucket.display < 0) { printf("%s\tL\t%s\t%d\n", name, hex(bucket.label).c_str(), bucket.type); }
    }
    for (Bucket &bucket : buckets) {
        uint8_t key[512];
        int32_t n = primary->getSortKey(bucket.lowerBoundary, key, 512);
        std::string keyHex;
        char b[4];
        for (int32_t i = 0; i < n - 1; i++) { snprintf(b, sizeof(b), "%02X", key[i]); keyHex += b; }   // without the final 00
        printf("%s\tB\t%s\t%d\t%s\n", name, hex(bucket.lowerBoundary).c_str(), bucket.displayIndex, keyHex.c_str());
    }
}

int main(int argc, char **argv) {
    // With the argument "english": the labels of English added to those of each locale (ICU4C's addLabels(Locale::getEnglish())).
    bool english = argc > 1 && strcmp(argv[1], "english") == 0;
    static char line[256];
    while (fgets(line, sizeof(line), stdin) != nullptr) {
        line[strcspn(line, "\n")] = 0;
        run(line, english);
    }
    return 0;
}

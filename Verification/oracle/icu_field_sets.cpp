// Prints dates as ICU4C writes the field sets of decision 108, in the same form as "icu4s-verify fieldsets". The rules
// that turn a field set into a skeleton are ICU4X's (FieldSetSkeleton.swift has the same, written again here from
// ICU4C's own date patterns); the pattern of the skeleton is ICU4C's DateTimePatternGenerator's, the text its
// SimpleDateFormat's.
// Arguments: the file of field sets (Verification/fieldset-cases.txt: one on each line), the file of instants (seconds
// since 1970, one on each line), the calendars (one argument). With a 4th argument "ranges", each line of the file of
// instants is 2 instants ("a b"), formatted as a range by ICU4C's DateIntervalFormat with the skeleton of the field set
// (the year variant and the minutes from the first instant; the minutes hidden only when both have none).
// A field set: "kind length alignment yearStyle precision zone", "-" for what it does not have; kind is d md ymd de mde
// ymde e y m ym t dt (with the date of the kind before t: ymdt) or zone; a zone is "style@identifier"
// (specificLong@Europe/Berlin). Without a zone, an instant is a local time (formatted at GMT).
// Standard input: one locale on each line (BCP 47, root is "und").
// Each line of the output: locale, calendar, field set, instant, the text.

#include <cmath>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <map>
#include <memory>
#include <sstream>
#include <string>
#include <vector>

#include "unicode/calendar.h"
#include "unicode/datefmt.h"
#include "unicode/dtitvfmt.h"
#include "unicode/dtptngen.h"
#include "unicode/smpdtfmt.h"
#include "unicode/timezone.h"

using namespace icu;

static std::vector<std::string> lines(const char *path) {
    std::vector<std::string> result;
    std::ifstream file(path);
    for (std::string line; std::getline(file, line);) { if (!line.empty()) { result.push_back(line); } }
    return result;
}

static std::string utf8(const UnicodeString &text) { std::string out; text.toUTF8String(out); return out; }

// The fields of a date pattern by their letter, as FieldSetRequest.lengths: stand-alone letters as format letters, the
// cyclic and related years as the year.
static std::map<char, std::string> lengths(const std::string &pattern) {
    std::map<char, std::string> result;
    bool quoted = false;
    char previous = 0;
    std::string run;
    auto flush = [&]() {
        if (previous && !run.empty()) {
            char letter = previous;
            char key = letter == 'L' ? 'M' : (letter == 'c' || letter == 'e') ? 'E' : (letter == 'U' || letter == 'r' || letter == 'u' || letter == 'Y') ? 'y' : letter;
            if (result.find(key) == result.end() || key == 'y') { result[key] += std::string(run.size(), key == 'y' ? letter : key); }
        }
        run.clear();
    };
    for (char c : pattern) {
        if (c == '\'') { flush(); previous = 0; quoted = !quoted; continue; }
        if (quoted) { continue; }
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
            if (c != previous) { flush(); previous = c; }
            run += c;
        } else if ((unsigned char)c < 0x80) {
            flush();
            previous = 0;
        } else {
            flush();
            previous = 0;
        }
    }
    flush();
    return result;
}

struct Request {
    bool year = false, month = false, day = false, weekday = false, column = false;
    std::string length, time, zone;
    int yearVariant = 0;
};

static std::string skeleton(const Request &r, const std::string &datePattern) {
    std::map<char, std::string> bag = lengths(datePattern);
    auto has = [&](char c) { return bag.find(c) != bag.end(); };
    bool longer = r.length == "long", medium = r.length == "medium";
    std::string text;
    if (r.year) {
        if (r.yearVariant == 0 || has('G')) {
            text += (has('G') ? bag['G'] : "") + (has('y') ? bag['y'] : "y");
        } else {
            text += r.yearVariant == 2 ? "Gy" : "y";
        }
    }
    if (r.month) {
        std::string letters = has('M') ? bag['M'] : (longer ? "MMMM" : medium ? "MMM" : "M");
        if (!r.year) {
            if (longer) { letters = "MMMM"; } else if (medium) { letters = "MMM"; } else if (!r.day) { letters = "M"; }
        }
        if (r.column && letters.size() <= 2) { letters = "MM"; }
        text += letters;
    }
    if (r.weekday) { text += longer ? "EEEE" : "E"; }
    if (r.day) {
        std::string letters = has('d') ? bag['d'] : "d";
        if (!r.year && (longer || medium || !r.month)) { letters = "d"; }
        if (r.column) { letters = "dd"; }
        text += letters;
    }
    if (!r.time.empty()) { text += r.column ? "j" + r.time : r.time; }
    text += r.zone;
    return text;
}

static std::string precisionLetters(const std::string &precision) {
    if (precision == "hour" || precision == "minuteOptional") { return "j"; }
    if (precision == "minute") { return "jm"; }
    if (precision == "second") { return "jms"; }
    if (precision.rfind("subsecond", 0) == 0) { return "jms" + std::string(std::stoi(precision.substr(9)), 'S'); }
    return "";
}

static std::string zoneLetters(const std::string &style) {
    static const std::map<std::string, std::string> letters = {
        {"specificLong", "zzzz"}, {"specificShort", "z"}, {"genericLong", "vvvv"}, {"genericShort", "v"},
        {"localizedOffsetLong", "OOOO"}, {"localizedOffsetShort", "O"}, {"location", "VVVV"}, {"exemplarCity", "VVV"}};
    return letters.at(style);
}

// The ambiguity of a year, as DateTimeFormatter.ambiguity: 0 unambiguous, 1 century, 2 era, 3 era and century.
static int ambiguity(const std::string &calendar, int era, int year) {
    if (calendar == "gregorian") {
        if (era == 0 || year <= 999) { return 3; }
        return (year >= 1950 && year <= 2049) ? 0 : 1;
    }
    if (calendar == "iso8601") { return 0; }
    if (calendar == "roc") { return era == 0 ? 3 : 1; }
    if (calendar == "chinese" || calendar == "dangi") { return 2; }
    return 1;
}

static int yearVariant(const std::string &style, int ambiguity) {
    if (style == "withEra") { return 2; }
    if (style == "full") { return ambiguity >= 2 ? 2 : 1; }
    return ambiguity == 1 ? 1 : ambiguity == 3 ? 2 : 0;
}

int main(int argc, char **argv) {
    std::vector<std::string> sets = lines(argv[1]), instants = lines(argv[2]);
    std::string calendar = argv[3];
    bool ranges = argc > 4 && strcmp(argv[4], "ranges") == 0;
    static char locale[256];
    while (fgets(locale, sizeof(locale), stdin) != nullptr) {
        locale[strcspn(locale, "\n")] = 0;
        std::string name = strcmp(locale, "und") == 0 ? "root" : locale;
        for (char &c : name) { if (c == '-') { c = '_'; } }
        std::string withCalendar = name + (name.find('@') == std::string::npos ? "@" : ";") + "calendar=" + calendar;
        Locale icuLocale = Locale::createFromName(withCalendar.c_str());
        UErrorCode status = U_ZERO_ERROR;
        std::unique_ptr<DateTimePatternGenerator> generator(DateTimePatternGenerator::createInstance(icuLocale, status));
        std::map<std::string, std::string> datePatterns;
        for (const char *length : {"long", "medium", "short"}) {
            DateFormat::EStyle style = strcmp(length, "long") == 0 ? DateFormat::kLong : strcmp(length, "medium") == 0 ? DateFormat::kMedium : DateFormat::kShort;
            std::unique_ptr<DateFormat> format(DateFormat::createDateInstance(style, icuLocale));
            UnicodeString pattern;
            if (format) { static_cast<SimpleDateFormat *>(format.get())->toPattern(pattern); }
            datePatterns[length] = utf8(pattern);
        }
        for (const std::string &set : sets) {
            std::istringstream words(set);
            std::string kind, length, alignment, yearStyle, precision, zone;
            words >> kind >> length >> alignment >> yearStyle >> precision >> zone;
            Request base;
            std::string dateKind = kind;
            if (kind == "zone") { dateKind = ""; }
            if (!dateKind.empty() && dateKind.back() == 't') { dateKind.pop_back(); }
            for (char c : dateKind) {
                if (c == 'y') { base.year = true; } else if (c == 'm') { base.month = true; } else if (c == 'd') { base.day = true; } else if (c == 'e') { base.weekday = true; }
            }
            base.length = length == "-" ? "medium" : length;
            base.column = alignment == "column";
            std::string zoneIdentifier;
            if (zone != "-") {
                size_t at = zone.find('@');
                base.zone = zoneLetters(zone.substr(0, at));
                zoneIdentifier = zone.substr(at + 1);
            }
            std::unique_ptr<TimeZone> timeZone(TimeZone::createTimeZone(zoneIdentifier.empty() ? "GMT" : zoneIdentifier.c_str()));
            for (const std::string &instant : instants) {
                char *rest = nullptr;
                double seconds = strtod(instant.c_str(), &rest);
                double secondsTo = ranges ? strtod(rest, nullptr) : seconds;
                // A range of times of day alone (PlainTime): both on the same day.
                if (ranges && kind == "t" && zone == "-") {
                    seconds = seconds - 86400.0 * std::floor(seconds / 86400.0);
                    secondsTo = secondsTo - 86400.0 * std::floor(secondsTo / 86400.0);
                }
                UDate date = seconds * 1000.0;
                // The fields of the date in the calendar, for the year variant and the minutes.
                UErrorCode local = U_ZERO_ERROR;
                std::unique_ptr<Calendar> fields(Calendar::createInstance(timeZone->clone(), icuLocale, local));
                fields->setTime(date, local);
                Request request = base;
                if (request.year) { request.yearVariant = yearVariant(yearStyle, ambiguity(calendar, fields->get(UCAL_ERA, local), fields->get(UCAL_YEAR, local))); }
                if (precision != "-") {
                    request.time = precision == "minuteOptional" ? "jm" : precisionLetters(precision);
                    std::unique_ptr<Calendar> other(fields->clone());
                    other->setTime(secondsTo * 1000.0, local);
                    if (precision == "minuteOptional" && fields->get(UCAL_MINUTE, local) == 0 && other->get(UCAL_MINUTE, local) == 0) {
                        UnicodeString hour = generator->getBestPattern(UnicodeString(base.column ? "jj" : "j"), base.column ? UDATPG_MATCH_HOUR_FIELD_LENGTH : UDATPG_MATCH_NO_OPTIONS, local);
                        // A 12-hour clock: the field h or K, not a letter in quotes ("HH 'Uhr'").
                        bool quoted = false, twelve = false;
                        for (int32_t i = 0; i < hour.length(); i++) {
                            char16_t c = hour.charAt(i);
                            if (c == u'\'') { quoted = !quoted; } else if (!quoted && (c == u'h' || c == u'K')) { twelve = true; }
                        }
                        if (twelve) { request.time = "j"; }
                    }
                }
                std::string text = skeleton(request, datePatterns[base.length]);
                if (ranges) {
                    std::unique_ptr<DateIntervalFormat> interval(DateIntervalFormat::createInstance(UnicodeString::fromUTF8(text), icuLocale, local));
                    UnicodeString out;
                    if (U_SUCCESS(local)) {
                        interval->setTimeZone(*timeZone);
                        DateInterval range(date, secondsTo * 1000.0);
                        FieldPosition position;
                        interval->format(&range, out, position, local);
                    }
                    printf("%s\t%s\t%s\t%s\t%s\n", locale, calendar.c_str(), set.c_str(), instant.c_str(), U_SUCCESS(local) ? utf8(out).c_str() : "ERROR");
                    continue;
                }
                UnicodeString pattern = generator->getBestPattern(UnicodeString::fromUTF8(text), base.column ? UDATPG_MATCH_HOUR_FIELD_LENGTH : UDATPG_MATCH_NO_OPTIONS, local);
                SimpleDateFormat format(pattern, icuLocale, local);
                format.setTimeZone(*timeZone);
                UnicodeString out;
                format.format(date, out);
                printf("%s\t%s\t%s\t%s\t%s\n", locale, calendar.c_str(), set.c_str(), instant.c_str(), U_SUCCESS(local) ? utf8(out).c_str() : "ERROR");
            }
        }
    }
    return 0;
}

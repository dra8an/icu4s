// The plural form that ICU4C gives for a number formatted with a pattern: PluralRules::select(FormattedNumber).
// ICU4C's data-driven number test does not check the plural column of numberformattestspecification.txt (its
// isSelectPass always passes); this prints what ICU4C gives, for the cases where the file has ICU4J's values.
// Arguments: a locale, then pairs of a number and a pattern. Each line: number, pattern, text, plural form, status.
//   icu_plural_select sr 2 0E0 5.09 0.0
#include <unicode/decimfmt.h>
#include <unicode/plurrule.h>
#include <unicode/numberformatter.h>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <string>
using namespace icu;
int main(int argc, char **argv) {
    // argv: locale, then pairs of number and pattern
    UErrorCode status = U_ZERO_ERROR;
    Locale locale(argv[1]);
    LocalPointer<PluralRules> rules(PluralRules::forLocale(locale, status));
    for (int i = 2; i + 1 < argc; i += 2) {
        status = U_ZERO_ERROR;
        DecimalFormat format(UnicodeString::fromUTF8(argv[i + 1]), DecimalFormatSymbols(locale, status), status);
        const number::LocalizedNumberFormatter *f = format.toNumberFormatter(status);
        std::string n = argv[i];
        double v = n == "Inf" ? INFINITY : n == "-Inf" ? -INFINITY : n == "NaN" ? NAN : atof(n.c_str());
        number::FormattedNumber fn = f->formatDouble(v, status);
        UnicodeString keyword = rules->select(fn, status);
        std::string out, text;
        keyword.toUTF8String(out);
        fn.toString(status).toUTF8String(text);
        printf("%s\t%s\t%s\t%s\t%s\n", n.c_str(), argv[i + 1], text.c_str(), out.c_str(), u_errorName(status));
    }
}

// For each charset that ICU4C's CharsetDetector names (ucsdet_getAllDetectableCharsets), whether ucnv_open opens it and
// its canonical name (ucnv_getName), and the same for the windows names that detectAll gives but the list leaves out,
// in the same form as "icu4s-verify charset-converters" (decision 172).

#include <cstdio>

#include "unicode/ucnv.h"
#include "unicode/ucsdet.h"
#include "unicode/uenum.h"

int main() {
    UErrorCode status = U_ZERO_ERROR;
    UCharsetDetector *detector = ucsdet_open(&status);
    // All recognizers, also IBM420 and IBM424, which are off by default.
    const char *off[] = {"IBM424_rtl", "IBM424_ltr", "IBM420_rtl", "IBM420_ltr"};
    for (const char *name : off) { ucsdet_setDetectableCharset(detector, name, true, &status); }
    UEnumeration *names = ucsdet_getDetectableCharsets(detector, &status);
    const char *name;
    while ((name = uenum_next(names, nullptr, &status)) != nullptr) {
        UErrorCode local = U_ZERO_ERROR;
        UConverter *converter = ucnv_open(name, &local);
        printf("%s\t%s\n", name, U_SUCCESS(local) ? ucnv_getName(converter, &local) : "none");
        if (converter) { ucnv_close(converter); }
    }
    uenum_close(names);
    // The names that detectAll gives but the list leaves out (the windows variants of the ISO-8859 recognizers).
    const char *variants[] = {"windows-1250", "windows-1252", "windows-1253", "windows-1254", "windows-1255"};
    for (const char *variant : variants) {
        UErrorCode local = U_ZERO_ERROR;
        UConverter *converter = ucnv_open(variant, &local);
        printf("%s\t%s\n", variant, U_SUCCESS(local) ? ucnv_getName(converter, &local) : "none");
        if (converter) { ucnv_close(converter); }
    }
    ucsdet_close(detector);
    return 0;
}

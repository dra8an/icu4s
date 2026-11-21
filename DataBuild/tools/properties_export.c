/*
 * The Unicode properties of ICU4C for the data build (DataBuild/kind_properties.py), from ICU4C's own API, so that the
 * data is ICU4C's and the values have ICU4C's numbers (UCharCategory, UScriptCode, ...). Decision 132.
 *
 * Usage: properties_export > properties.txt
 * Lines (fields separated by tabs; names are all the aliases of ICU4C, short name first, separated by "|"):
 *   binary  <UProperty>  <names>  <ranges: start-end,...>  <strings: hex hex ...,...>  (u_getBinaryPropertySet; the strings of
 *           the properties of strings, as Basic_Emoji)
 *   age     <UProperty>  <names>  <ranges: start-end:major.minor,...>              (u_charAge, where it is not 0.0)
 *   int     <UProperty>  <names>  <min>  <max>  <ranges: start-end:value,...>  (u_getIntPropertyMap, the ranges whose value is not 0)
 *   value   <UProperty>  <value>  <names>                                       (u_getPropertyValueName)
 *   numeric <ranges: start-end:value,...>                                       (u_getNumericValue, where it has one; %.17g)
 *   scx     <ranges: start-end:script script ...,...>                           (uscript_getScriptExtensions, where it is not only sc)
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "unicode/uchar.h"
#include "unicode/uscript.h"
#include "unicode/uset.h"
#include "unicode/ucpmap.h"
#include "unicode/utf16.h"

static void names(UProperty p) {
    for (int choice = 0; choice < 8; choice++) {
        const char *name = u_getPropertyName(p, (UPropertyNameChoice)choice);
        if (name == NULL) { if (choice == 0) { continue; } break; }
        printf("%s%s", choice ? "|" : "", name);
    }
}

static void valueNames(UProperty p, int32_t v) {
    int first = 1;
    for (int choice = 0; choice < 8; choice++) {
        const char *name = u_getPropertyValueName(p, v, (UPropertyNameChoice)choice);
        if (name == NULL) { if (choice == 0) { printf("|"); first = 0; continue; } break; }
        printf("%s%s", first ? "" : "|", name);
        first = 0;
    }
}

int main(void) {
    UErrorCode status = U_ZERO_ERROR;
    for (UProperty p = UCHAR_BINARY_START; p < UCHAR_BINARY_LIMIT; p = (UProperty)(p + 1)) {
        const USet *set = u_getBinaryPropertySet(p, &status);
        if (U_FAILURE(status)) { fprintf(stderr, "binary %d: %s\n", p, u_errorName(status)); return 1; }
        printf("binary\t%d\t", p); names(p); printf("\t");
        int32_t n = uset_getRangeCount(set), items = uset_getItemCount(set);
        for (int32_t i = 0; i < n; i++) {
            UChar32 start, end;
            uset_getItem(set, i, &start, &end, NULL, 0, &status);
            printf("%s%X-%X", i ? "," : "", start, end);
        }
        printf("\t");
        for (int32_t i = n; i < items; i++) {
            UChar32 start, end;
            UChar string[256];
            int32_t length = uset_getItem(set, i, &start, &end, string, 256, &status);
            printf("%s", i > n ? "," : "");
            for (int32_t k = 0; k < length;) { UChar32 c; U16_NEXT(string, k, length, c); printf("%s%X", k > U16_LENGTH(c) ? " " : "", c); }
        }
        printf("\n");
    }
    for (UProperty p = UCHAR_INT_START; p < UCHAR_INT_LIMIT; p = (UProperty)(p + 1)) {
        const UCPMap *map = u_getIntPropertyMap(p, &status);
        if (U_FAILURE(status)) { fprintf(stderr, "int %d: %s\n", p, u_errorName(status)); return 1; }
        int32_t min = u_getIntPropertyMinValue(p), max = u_getIntPropertyMaxValue(p);
        printf("int\t%d\t", p); names(p); printf("\t%d\t%d\t", min, max);
        UChar32 start = 0, end;
        uint32_t value;
        int first = 1;
        while ((end = ucpmap_getRange(map, start, UCPMAP_RANGE_NORMAL, 0, NULL, NULL, &value)) >= 0) {
            if (value != 0) { printf("%s%X-%X:%u", first ? "" : ",", start, end, value); first = 0; }
            start = end + 1;
        }
        printf("\n");
        for (int32_t v = min; v <= max; v++) { printf("value\t%d\t%d\t", p, v); valueNames(p, v); printf("\n"); }
    }
    /* The general category mask: its names (for patterns like [:L:]); the values are masks of UCharCategory. */
    printf("mask\t%d\t", UCHAR_GENERAL_CATEGORY_MASK); names(UCHAR_GENERAL_CATEGORY_MASK); printf("\n");
    const char *masks[] = {"C", "Cc", "Cf", "Cn", "Co", "Cs", "L", "LC", "Ll", "Lm", "Lo", "Lt", "Lu", "M", "Mc", "Me", "Mn", "N", "Nd", "Nl", "No",
                           "P", "Pc", "Pd", "Pe", "Pf", "Pi", "Po", "Ps", "S", "Sc", "Sk", "Sm", "So", "Z", "Zl", "Zp", "Zs"};
    for (size_t i = 0; i < sizeof(masks) / sizeof(masks[0]); i++) {
        int32_t v = u_getPropertyValueEnum(UCHAR_GENERAL_CATEGORY_MASK, masks[i]);
        printf("value\t%d\t%d\t", UCHAR_GENERAL_CATEGORY_MASK, v); valueNames(UCHAR_GENERAL_CATEGORY_MASK, v); printf("\n");
    }
    /* Age. */
    printf("age\t%d\t", UCHAR_AGE); names(UCHAR_AGE); printf("\t");
    {
        int first = 1;
        UChar32 runStart = -1; int runValue = 0;
        for (UChar32 c = 0; c <= 0x110000; c++) {
            int v = 0;
            if (c <= 0x10FFFF) { UVersionInfo age; u_charAge(c, age); v = age[0] << 8 | age[1]; }
            if (runStart >= 0 && (c > 0x10FFFF || v != runValue)) {
                printf("%s%X-%X:%d.%d", first ? "" : ",", runStart, c - 1, runValue >> 8, runValue & 0xFF); first = 0; runStart = -1;
            }
            if (c <= 0x10FFFF && v != 0 && runStart < 0) { runStart = c; runValue = v; }
        }
        printf("\n");
    }
    /* Numeric values. */
    printf("numeric\t%d\t", UCHAR_NUMERIC_VALUE); names(UCHAR_NUMERIC_VALUE); printf("\t");
    int first = 1;
    UChar32 runStart = -1; double runValue = 0;
    for (UChar32 c = 0; c <= 0x110000; c++) {
        double v = c <= 0x10FFFF ? u_getNumericValue(c) : U_NO_NUMERIC_VALUE;
        if (runStart >= 0 && (c > 0x10FFFF || v != runValue)) {
            printf("%s%X-%X:%.17g", first ? "" : ",", runStart, c - 1, runValue); first = 0; runStart = -1;
        }
        if (c <= 0x10FFFF && v != U_NO_NUMERIC_VALUE && runStart < 0) { runStart = c; runValue = v; }
    }
    printf("\n");
    /* Script extensions where they are not just the script. */
    printf("scx\t%d\t", UCHAR_SCRIPT_EXTENSIONS); names(UCHAR_SCRIPT_EXTENSIONS); printf("\t");
    first = 1;
    char previous[512] = "", current[512];
    runStart = -1;
    for (UChar32 c = 0; c <= 0x110000; c++) {
        current[0] = 0;
        if (c <= 0x10FFFF) {
            UScriptCode scripts[64];
            UErrorCode s = U_ZERO_ERROR;
            int32_t n = uscript_getScriptExtensions(c, scripts, 64, &s);
            if (n > 1 || (n == 1 && scripts[0] != uscript_getScript(c, &s))) {
                size_t at = 0;
                for (int32_t i = 0; i < n; i++) { at += snprintf(current + at, sizeof(current) - at, "%s%d", i ? " " : "", scripts[i]); }
            }
        }
        if (runStart >= 0 && strcmp(current, previous) != 0) {
            printf("%s%X-%X:%s", first ? "" : ",", runStart, c - 1, previous); first = 0; runStart = -1;
        }
        if (current[0] && runStart < 0) { runStart = c; }
        strcpy(previous, current);
    }
    printf("\n");
    /* Other names: the properties that are neither binary nor int (for the names table). */
    for (UProperty p = UCHAR_STRING_START; p < UCHAR_STRING_LIMIT; p = (UProperty)(p + 1)) {
        if (p == UCHAR_AGE) { continue; }
        printf("string\t%d\t", p); names(p); printf("\n");
    }
    return 0;
}

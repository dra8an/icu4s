// A small app that uses 5 services of ICU4C. Each argument is one request, "service:locale":
//   regions:de  languages:de  dates:de  collate:de  currency:de
//
// With ICU4S_RECORD=<file>, the app writes every data access of ICU to that file.
// This needs an ICU that is built with --enable-tracing. With another ICU, the file stays empty.

#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "unicode/ucol.h"
#include "unicode/udat.h"
#include "unicode/uloc.h"
#include "unicode/unumberformatter.h"
#include "unicode/ustring.h"
#include "unicode/utrace.h"
#include "unicode/uversion.h"

static FILE *record = NULL;

static void U_CALLCONV traceData(const void *context, int32_t fnNumber, int32_t level, const char *fmt, va_list args) {
    (void)context; (void)level; (void)fmt;
    if (record == NULL) { return; }
    if (fnNumber == UTRACE_UDATA_RESOURCE) {
        const char *type = va_arg(args, const char *);
        const char *file = va_arg(args, const char *);
        const char *path = va_arg(args, const char *);
        fprintf(record, "resource\t%s\t%s\t%s\n", file, path, type);
    } else if (fnNumber == UTRACE_UDATA_BUNDLE) {
        fprintf(record, "bundle\t%s\n", va_arg(args, const char *));
    } else if (fnNumber == UTRACE_UDATA_DATA_FILE) {
        fprintf(record, "file\t%s\n", va_arg(args, const char *));
    } else if (fnNumber == UTRACE_UDATA_RES_FILE) {
        fprintf(record, "resfile\t%s\n", va_arg(args, const char *));
    }
}

// Prints one result line. A warning of ICU (for example a fallback to root) is part of the line.
static void emit(const char *request, const UChar *text, int32_t length, UErrorCode status) {
    char utf8[1024];
    UErrorCode convert = U_ZERO_ERROR;
    if (U_FAILURE(status)) {
        printf("%-14s ERROR %s\n", request, u_errorName(status));
        return;
    }
    u_strToUTF8(utf8, sizeof(utf8), NULL, text, length, &convert);
    printf("%-14s %s%s%s%s\n", request, utf8,
           status == U_ZERO_ERROR ? "" : "   [", status == U_ZERO_ERROR ? "" : u_errorName(status), status == U_ZERO_ERROR ? "" : "]");
}

static void displayNames(const char *request, const char *locale, int languages) {
    static const char *const regions[] = {"und_DE", "und_JP", "und_US", "und_BR"};
    static const char *const languageIDs[] = {"de", "ja", "fr", "sv"};
    UChar line[512];
    int32_t used = 0;
    UErrorCode worst = U_ZERO_ERROR;
    for (int i = 0; i < 4; i++) {
        UErrorCode status = U_ZERO_ERROR;
        UChar name[128];
        int32_t length = languages
            ? uloc_getDisplayLanguage(languageIDs[i], locale, name, 128, &status)
            : uloc_getDisplayCountry(regions[i], locale, name, 128, &status);
        if (U_FAILURE(status)) { emit(request, NULL, 0, status); return; }
        if (status != U_ZERO_ERROR) { worst = status; }
        if (i > 0) { line[used++] = ','; line[used++] = ' '; }
        u_memcpy(line + used, name, length);
        used += length;
    }
    emit(request, line, used, worst);
}

static void dates(const char *request, const char *locale) {
    static const UChar zone[] = {'E','u','r','o','p','e','/','B','e','r','l','i','n',0};
    UErrorCode status = U_ZERO_ERROR;
    UChar text[256];
    int32_t length = 0;
    UDateFormat *format = udat_open(UDAT_LONG, UDAT_LONG, locale, zone, -1, NULL, 0, &status);
    if (U_SUCCESS(status)) {
        length = udat_format(format, 1794830400000.0, text, 256, NULL, &status);  // 2026-11-16 12:00 UTC
    }
    emit(request, text, length, status);
    if (format != NULL) { udat_close(format); }
}

static UCollator *sortCollator = NULL;

static int compareWords(const void *a, const void *b) {
    UErrorCode status = U_ZERO_ERROR;
    return (int)ucol_strcollUTF8(sortCollator, *(const char *const *)a, -1, *(const char *const *)b, -1, &status);
}

static void collate(const char *request, const char *locale) {
    const char *words[] = {"Zebra", "Äpfel", "Apfel", "zebra", "Österreich", "Oslo", "Ärger", "Azur", "Zypern", "Ypsilon"};
    UErrorCode status = U_ZERO_ERROR;
    UChar line[512];
    char joined[512] = "";
    int32_t length = 0;
    sortCollator = ucol_open(locale, &status);
    if (U_SUCCESS(status)) {
        UErrorCode convert = U_ZERO_ERROR;
        qsort(words, 10, sizeof(words[0]), compareWords);
        for (int i = 0; i < 10; i++) {
            if (i > 0) { strcat(joined, " < "); }
            strcat(joined, words[i]);
        }
        u_strFromUTF8(line, 512, &length, joined, -1, &convert);
    }
    emit(request, line, length, status);
    if (sortCollator != NULL) { ucol_close(sortCollator); sortCollator = NULL; }
}

static void currency(const char *request, const char *locale) {
    static const UChar skeleton[] = {'c','u','r','r','e','n','c','y','/','E','U','R',0};
    UErrorCode status = U_ZERO_ERROR;
    UChar text[128];
    int32_t length = 0;
    UNumberFormatter *formatter = unumf_openForSkeletonAndLocale(skeleton, -1, locale, &status);
    UFormattedNumber *result = unumf_openResult(&status);
    if (U_SUCCESS(status)) {
        unumf_formatDouble(formatter, 1234567.891, result, &status);
        length = unumf_resultToString(result, text, 128, &status);
    }
    emit(request, text, length, status);
    if (result != NULL) { unumf_closeResult(result); }
    if (formatter != NULL) { unumf_close(formatter); }
}

int main(int argc, char **argv) {
    const char *recordPath = getenv("ICU4S_RECORD");
    if (recordPath != NULL) {
        record = fopen(recordPath, "w");
        utrace_setFunctions(NULL, NULL, NULL, traceData);
        utrace_setLevel(UTRACE_VERBOSE);
    }

    UVersionInfo version;
    char versionText[U_MAX_VERSION_STRING_LENGTH];
    u_getVersion(version);
    u_versionToString(version, versionText);
    printf("ICU %s\n", versionText);

    for (int i = 1; i < argc; i++) {
        char service[32];
        const char *colon = strchr(argv[i], ':');
        if (colon == NULL || colon - argv[i] >= (long)sizeof(service)) { printf("%-14s ERROR bad request\n", argv[i]); continue; }
        memcpy(service, argv[i], colon - argv[i]);
        service[colon - argv[i]] = 0;
        const char *locale = colon + 1;
        if (strcmp(service, "regions") == 0) { displayNames(argv[i], locale, 0); }
        else if (strcmp(service, "languages") == 0) { displayNames(argv[i], locale, 1); }
        else if (strcmp(service, "dates") == 0) { dates(argv[i], locale); }
        else if (strcmp(service, "collate") == 0) { collate(argv[i], locale); }
        else if (strcmp(service, "currency") == 0) { currency(argv[i], locale); }
        else { printf("%-14s ERROR unknown service\n", argv[i]); }
    }

    if (record != NULL) { fclose(record); }
    return 0;
}

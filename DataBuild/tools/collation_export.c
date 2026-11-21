/*
 * The collation data of ICU4C for the data build (the kind collation, DataBuild/kind_collation.py), after
 * utils/collation/extract_tailoring.c of the user's collation branch of swift-foundation: for each locale of standard
 * input, the tailoring that ICU4C's collator of that locale uses (the actual locale of ucol_open: "sv", "zh@collation=stroke",
 * "root"; without a type, the default type of that locale, collations/default), and the compiled binary of that tailoring
 * (%%CollationBin, the "UCol" format with its data header). (ucol_getFunctionalEquivalent fails for some identifiers that
 * ucol_open resolves, such as az_Cyrl.)
 *
 * Usage: collation_export <out-dir> < locales
 * Writes <out-dir>/<tailoring>.bin for each tailoring once ("zh@collation=pinyin" is zh-pinyin.bin), and prints for each
 * locale: the locale, the tab, the file name (empty for root).
 *
 * collation_export --types: prints the collation types of ICU4C (ucol_getKeywordValues), one on each line.
 * collation_export --types <out-dir> <type>... < locales: for each locale and each type, the collator of
 * "<locale>@collation=<type>" (ucol_cloneBinary, the same bytes as %%CollationBin): prints the locale, the type and
 * "=" when it is the locale's default collator (ICU4C gives the default for a type that the locale does not have), ""
 * for the root order, else the file name of the binary (by a hash of its bytes, written once).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "unicode/ucol.h"
#include "unicode/ures.h"
#include "unicode/uloc.h"
#include "unicode/ustring.h"

static uint8_t *clone(const char *locale, int32_t *length) {
    UErrorCode status = U_ZERO_ERROR;
    UCollator *collator = ucol_open(locale, &status);
    if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", locale, u_errorName(status)); exit(1); }
    *length = ucol_cloneBinary(collator, NULL, 0, &status);
    status = U_ZERO_ERROR;
    uint8_t *bytes = malloc((size_t)*length);
    ucol_cloneBinary(collator, bytes, *length, &status);
    ucol_close(collator);
    if (U_FAILURE(status)) { fprintf(stderr, "%s: %s\n", locale, u_errorName(status)); exit(1); }
    return bytes;
}

static int types(int argc, char **argv) {
    if (argc == 2) {
        UErrorCode status = U_ZERO_ERROR;
        UEnumeration *values = ucol_getKeywordValues("collation", &status);
        const char *value;
        while ((value = uenum_next(values, NULL, &status)) != NULL) { printf("%s\n", value); }
        uenum_close(values);
        return 0;
    }
    int32_t rootLength = 0;
    uint8_t *root = clone("root", &rootLength);
    static char line[256];
    while (fgets(line, sizeof(line), stdin) != NULL) {
        line[strcspn(line, "\n")] = 0;
        char name[256];
        snprintf(name, sizeof(name), "%s", strcmp(line, "und") == 0 ? "root" : line);
        for (char *p = name; *p; p++) { if (*p == '-') { *p = '_'; } }
        int32_t defaultLength = 0;
        uint8_t *defaults = clone(name, &defaultLength);
        for (int t = 3; t < argc; t++) {
            char full[320];
            snprintf(full, sizeof(full), "%s@collation=%s", name, argv[t]);
            int32_t length = 0;
            uint8_t *bytes = clone(full, &length);
            if (length == defaultLength && memcmp(bytes, defaults, (size_t)length) == 0) { printf("%s\t%s\t=\n", line, argv[t]); }
            else if (length == rootLength && memcmp(bytes, root, (size_t)length) == 0) { printf("%s\t%s\t\n", line, argv[t]); }
            else {
                uint32_t hash = 2166136261u;
                for (int32_t i = 0; i < length; i++) { hash = (hash ^ bytes[i]) * 16777619u; }
                char file[64], path[1024];
                snprintf(file, sizeof(file), "%08x-%d.bin", hash, length);
                snprintf(path, sizeof(path), "%s/%s", argv[2], file);
                FILE *exists = fopen(path, "rb");
                if (exists) { fclose(exists); } else { FILE *out = fopen(path, "wb"); fwrite(bytes, 1, (size_t)length, out); fclose(out); }
                printf("%s\t%s\t%s\n", line, argv[t], file);
            }
            free(bytes);
        }
        free(defaults);
    }
    return 0;
}

int main(int argc, char **argv) {
    if (argc >= 2 && strcmp(argv[1], "--types") == 0) { return types(argc, argv); }
    static char line[256];
    while (fgets(line, sizeof(line), stdin) != NULL) {
        line[strcspn(line, "\n")] = 0;
        char name[256];
        snprintf(name, sizeof(name), "%s", strcmp(line, "und") == 0 ? "root" : line);
        for (char *p = name; *p; p++) { if (*p == '-') { *p = '_'; } }
        UErrorCode status = U_ZERO_ERROR;
        UCollator *collator = ucol_open(name, &status);
        const char *actual = ucol_getLocaleByType(collator, ULOC_ACTUAL_LOCALE, &status);
        if (U_FAILURE(status) || actual == NULL) { fprintf(stderr, "%s: %s\n", line, u_errorName(status)); return 1; }
        char base[128], type[64] = "";
        uloc_getBaseName(actual, base, sizeof(base), &status);
        int32_t typeLength = uloc_getKeywordValue(actual, "collation", type, sizeof(type), &status);
        ucol_close(collator);
        if (typeLength <= 0) {
            // The default type of the locale: collations/default of the locale or of the first parent (by truncation) that
            // has one; else standard.
            snprintf(type, sizeof(type), "standard");
            char at[128];
            snprintf(at, sizeof(at), "%s", base);
            for (int depth = 0; depth < 8; depth++) {
                UErrorCode local = U_ZERO_ERROR;
                UResourceBundle *b = ures_openDirect(U_ICUDATA_NAME "-coll", at, &local);
                UResourceBundle *c = ures_getByKey(b, "collations", NULL, &local);
                UResourceBundle *d = ures_getByKey(c, "default", NULL, &local);
                int32_t n = 0;
                const UChar *u = U_SUCCESS(local) ? ures_getString(d, &n, &local) : NULL;
                ures_close(d); ures_close(c); ures_close(b);
                if (u != NULL && n > 0 && n < 63) { u_UCharsToChars(u, type, n); type[n] = 0; break; }
                if (strcmp(at, "root") == 0) { break; }
                char parent[128];
                UErrorCode p = U_ZERO_ERROR;
                uloc_getParent(at, parent, sizeof(parent), &p);
                snprintf(at, sizeof(at), "%s", parent[0] ? parent : "root");
            }
        }
        // Root (ICU names it "root" or ""): no tailoring.
        if ((base[0] == 0 || strcmp(base, "root") == 0) && strcmp(type, "standard") == 0) { printf("%s\t\n", line); continue; }
        char file[256];
        if (strcmp(type, "standard") == 0) { snprintf(file, sizeof(file), "%s.bin", base); }
        else { snprintf(file, sizeof(file), "%s-%s.bin", base, type); }
        char path[1024];
        snprintf(path, sizeof(path), "%s/%s", argv[1], file);
        FILE *exists = fopen(path, "rb");
        if (exists) { fclose(exists); printf("%s\t%s\n", line, file); continue; }
        status = U_ZERO_ERROR;
        UResourceBundle *bundle = ures_openDirect(U_ICUDATA_NAME "-coll", base, &status);
        UResourceBundle *collations = ures_getByKey(bundle, "collations", NULL, &status);
        UResourceBundle *t = ures_getByKey(collations, type, NULL, &status);
        UResourceBundle *bin = ures_getByKey(t, "%%CollationBin", NULL, &status);
        int32_t length = 0;
        const uint8_t *bytes = ures_getBinary(bin, &length, &status);
        if (U_FAILURE(status) || length <= 0) { fprintf(stderr, "%s (%s %s): %s\n", line, base, type, u_errorName(status)); return 1; }
        FILE *out = fopen(path, "wb");
        fwrite(bytes, 1, (size_t)length, out);
        fclose(out);
        ures_close(bin); ures_close(t); ures_close(collations); ures_close(bundle);
        printf("%s\t%s\n", line, file);
    }
    return 0;
}

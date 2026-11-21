// Prints every Unicode property of ICU4C, code point by code point, as ranges, in the same form as "icu4s-verify
// properties": "<UProperty>\t<start-end:value,...>" for the binary properties (u_hasBinaryProperty: value 1), the
// enumerated ones (u_getIntPropertyValue, value 0 left out), the numeric values (u_getNumericValue, the bits of the
// double in hexadecimal) and the script extensions where they are not just the script (uscript_getScriptExtensions).
// Standard input: one property on each line, "<type>\t<UProperty>" (the types of DataBuild/properties.tsv).

#include <cstdio>
#include <cstring>
#include <string>

#include "unicode/uchar.h"
#include "unicode/uscript.h"

static std::string value(const char *type, int property, UChar32 c) {
    char buffer[512];
    if (strcmp(type, "binary") == 0) { return u_hasBinaryProperty(c, (UProperty)property) ? "1" : ""; }
    if (strcmp(type, "int") == 0) {
        int32_t v = u_getIntPropertyValue(c, (UProperty)property);
        if (v == 0) { return ""; }
        snprintf(buffer, sizeof(buffer), "%d", v);
        return buffer;
    }
    if (strcmp(type, "numeric") == 0) {
        double v = u_getNumericValue(c);
        if (v == U_NO_NUMERIC_VALUE) { return ""; }
        unsigned long long bits;
        memcpy(&bits, &v, 8);
        snprintf(buffer, sizeof(buffer), "%llx", bits);
        return buffer;
    }
    if (strcmp(type, "age") == 0) {
        UVersionInfo age;
        u_charAge(c, age);
        if (age[0] == 0 && age[1] == 0) { return ""; }
        snprintf(buffer, sizeof(buffer), "%d.%d", age[0], age[1]);
        return buffer;
    }
    UScriptCode scripts[64];
    UErrorCode status = U_ZERO_ERROR;
    int32_t n = uscript_getScriptExtensions(c, scripts, 64, &status);
    if (n == 1 && scripts[0] == uscript_getScript(c, &status)) { return ""; }
    std::string out;
    for (int32_t i = 0; i < n; i++) { snprintf(buffer, sizeof(buffer), "%s%d", i ? " " : "", scripts[i]); out += buffer; }
    return out;
}

int main() {
    char type[32];
    int property;
    while (scanf("%31s %d", type, &property) == 2) {
        std::string parts, current = value(type, property, 0);
        UChar32 start = 0;
        for (UChar32 c = 1; c <= 0x110000; c++) {
            std::string v = c <= 0x10FFFF ? value(type, property, c) : "end";
            if (v != current) {
                if (!current.empty()) {
                    char range[64];
                    snprintf(range, sizeof(range), "%s%X-%X:", parts.empty() ? "" : ",", start, c - 1);
                    parts += range + current;
                }
                start = c;
                current = v;
            }
        }
        printf("%d\t%s\n", property, parts.c_str());
    }
    return 0;
}

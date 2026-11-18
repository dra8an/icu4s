// What ICU4C says about a converter, in the same form as "icu4s-verify converter-info".
// Standard input: one converter name on each line. Each line of the output, with tabs: the name; ucnv_getName;
// ucnv_getType; ucnv_getMinCharSize; ucnv_getMaxCharSize; ucnv_getCCSID; ucnv_getPlatform; ucnv_isFixedWidth (0/1);
// ucnv_isAmbiguous (0/1); ucnv_getSubstChars in hex; ucnv_getStarters (the bytes that start a character of more
// than one byte, in hex, or "-" where ICU4C gives an error); or the name and "-" if the converter does not open.
#include <cstdio>
#include <iostream>
#include <string>
#include "unicode/ucnv.h"

int main() {
    std::string name;
    while (std::getline(std::cin, name)) {
        UErrorCode error = U_ZERO_ERROR;
        UConverter *converter = ucnv_open(name.c_str(), &error);
        if (U_FAILURE(error)) { std::cout << name << "\t-\n"; continue; }
        std::string out = name + "\t" + ucnv_getName(converter, &error);
        char buffer[64];
        error = U_ZERO_ERROR;
        int32_t ccsid = ucnv_getCCSID(converter, &error);
        UConverterPlatform platform = ucnv_getPlatform(converter, &error);
        snprintf(buffer, sizeof buffer, "\t%d\t%d\t%d\t%d\t%d", (int)ucnv_getType(converter), ucnv_getMinCharSize(converter),
                 ucnv_getMaxCharSize(converter), U_FAILURE(error) ? -9 : ccsid, (int)platform);
        out += buffer;
        error = U_ZERO_ERROR;
        UBool fixed = ucnv_isFixedWidth(converter, &error);
        out += std::string("\t") + (fixed ? "1" : "0") + "\t" + (ucnv_isAmbiguous(converter) ? "1" : "0") + "\t";
        char sub[8];
        int8_t length = 8;
        error = U_ZERO_ERROR;
        ucnv_getSubstChars(converter, sub, &length, &error);
        for (int i = 0; i < length; i++) { snprintf(buffer, sizeof buffer, "%02x", (unsigned char)sub[i]); out += buffer; }
        UBool starters[256];
        error = U_ZERO_ERROR;
        ucnv_getStarters(converter, starters, &error);
        out += "\t";
        if (U_FAILURE(error)) {
            out += "-";
        } else {
            for (int i = 0; i < 256; i++) { if (starters[i]) { snprintf(buffer, sizeof buffer, "%02x", i); out += buffer; } }
        }
        std::cout << out << "\n";
        ucnv_close(converter);
    }
}

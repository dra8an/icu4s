// Converts with ICU4C's converters, in the same form as "icu4s-verify convert".
// Standard input: one case on each line, with tabs between its parts:
//   the converter, "to" or "from" (Unicode), the callback, the size of the pieces (0: all at once), the input in hex
// The callback as in ICU4C's conversion.txt: "?" substitute, "0" skip, "." stop, "&" escape, and a letter for its option.
// The input: bytes, or UTF-16 code units of 4 digits. Each line of the output: the case, the result in hex, the
// offsets (only for a conversion all at once), the error ("" for none), the input of the error in hex.

#include <cstdio>
#include <cstring>
#include <iostream>
#include <string>
#include <vector>

#include "unicode/ucnv.h"
#include "unicode/ucnv_err.h"

static std::vector<std::string> split(const std::string &line) {
    std::vector<std::string> fields;
    size_t start = 0;
    for (;;) {
        size_t tab = line.find('\t', start);
        fields.push_back(line.substr(start, tab == std::string::npos ? std::string::npos : tab - start));
        if (tab == std::string::npos) { break; }
        start = tab + 1;
    }
    return fields;
}

static const char *errorName(UErrorCode code) {
    switch (code) {
    case U_ILLEGAL_CHAR_FOUND: return "illegal";
    case U_INVALID_CHAR_FOUND: return "invalid";
    case U_TRUNCATED_CHAR_FOUND: return "truncated";
    case U_ILLEGAL_ESCAPE_SEQUENCE: return "illesc";
    case U_UNSUPPORTED_ESCAPE_SEQUENCE: return "unsuppesc";
    default: return U_FAILURE(code) ? u_errorName(code) : "";
    }
}

int main() {
    std::string line;
    static char options[256][2];
    for (int i = 0; i < 256; i++) { options[i][0] = (char)i; options[i][1] = 0; }
    while (std::getline(std::cin, line)) {
        std::vector<std::string> fields = split(line);
        UErrorCode status = U_ZERO_ERROR;
        UConverter *converter = ucnv_open(fields[0].c_str(), &status);
        if (U_FAILURE(status)) {
            printf("%s\tno converter\n", line.c_str());
            continue;
        }
        bool to = fields[1] == "to";
        const std::string &callback = fields[2];
        const void *option = callback.size() > 1 ? options[(unsigned char)callback[1]] : nullptr;
        char kind = callback.empty() ? '?' : callback[0];
        if (to) {
            UConverterToUCallback function = kind == '.' ? UCNV_TO_U_CALLBACK_STOP : kind == '0' ? UCNV_TO_U_CALLBACK_SKIP
                : kind == '&' ? UCNV_TO_U_CALLBACK_ESCAPE : UCNV_TO_U_CALLBACK_SUBSTITUTE;
            ucnv_setToUCallBack(converter, function, option, nullptr, nullptr, &status);
        } else {
            UConverterFromUCallback function = kind == '.' ? UCNV_FROM_U_CALLBACK_STOP : kind == '0' ? UCNV_FROM_U_CALLBACK_SKIP
                : kind == '&' ? UCNV_FROM_U_CALLBACK_ESCAPE : UCNV_FROM_U_CALLBACK_SUBSTITUTE;
            ucnv_setFromUCallBack(converter, function, option, nullptr, nullptr, &status);
        }
        int step = atoi(fields[3].c_str());
        const std::string &hex = fields[4];
        std::string result, offsetText, invalid;
        status = U_ZERO_ERROR;
        if (to) {
            std::vector<char> source;
            for (size_t i = 0; i + 1 < hex.size(); i += 2) { source.push_back((char)strtol(hex.substr(i, 2).c_str(), nullptr, 16)); }
            std::vector<UChar> target(source.size() * 12 + 64);
            std::vector<int32_t> offsets(target.size());
            const char *s = source.data(), *end = source.data() + source.size();
            UChar *t = target.data();
            do {
                const char *limit = step == 0 || end - s <= step ? end : s + step;
                ucnv_toUnicode(converter, &t, target.data() + target.size(), &s, limit, step == 0 ? offsets.data() : nullptr, limit == end, &status);
            } while (U_SUCCESS(status) && s < end);
            char buffer[16];
            for (UChar *p = target.data(); p < t; p++) { snprintf(buffer, sizeof buffer, "%04x", *p); result += buffer; }
            if (step == 0) {
                for (int i = 0; i < t - target.data(); i++) { offsetText += (i ? "," : "") + std::to_string(offsets[i]); }
            }
            if (U_FAILURE(status)) {
                char bytes[32];
                int8_t length = 32;
                UErrorCode other = U_ZERO_ERROR;
                ucnv_getInvalidChars(converter, bytes, &length, &other);
                for (int i = 0; i < length; i++) { snprintf(buffer, sizeof buffer, "%02x", (unsigned char)bytes[i]); invalid += buffer; }
            }
        } else {
            std::vector<UChar> source;
            for (size_t i = 0; i + 3 < hex.size(); i += 4) { source.push_back((UChar)strtol(hex.substr(i, 4).c_str(), nullptr, 16)); }
            std::vector<char> target(source.size() * 40 + 64);
            std::vector<int32_t> offsets(target.size());
            const UChar *s = source.data(), *end = source.data() + source.size();
            char *t = target.data();
            do {
                const UChar *limit = step == 0 || end - s <= step ? end : s + step;
                ucnv_fromUnicode(converter, &t, target.data() + target.size(), &s, limit, step == 0 ? offsets.data() : nullptr, limit == end, &status);
            } while (U_SUCCESS(status) && s < end);
            char buffer[16];
            for (char *p = target.data(); p < t; p++) { snprintf(buffer, sizeof buffer, "%02x", (unsigned char)*p); result += buffer; }
            if (step == 0) {
                for (int i = 0; i < t - target.data(); i++) { offsetText += (i ? "," : "") + std::to_string(offsets[i]); }
            }
            if (U_FAILURE(status)) {
                UChar units[8];
                int8_t length = 8;
                UErrorCode other = U_ZERO_ERROR;
                ucnv_getInvalidUChars(converter, units, &length, &other);
                for (int i = 0; i < length; i++) { snprintf(buffer, sizeof buffer, "%04x", units[i]); invalid += buffer; }
            }
        }
        printf("%s\t%s\t%s\t%s\t%s\n", line.c_str(), result.c_str(), offsetText.c_str(), errorName(status), invalid.c_str());
        ucnv_close(converter);
    }
    return 0;
}

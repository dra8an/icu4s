// ucnv_getNextUChar of ICU4C, in the same form as "icu4s-verify next-uchar".
// Standard input: one case on each line, with tabs: the converter, the callback (as in conversion.txt: "?", "0",
// "."), the input bytes in hex. Each line of the output: the case, a tab, and the result of each call until the end of
// the input, with commas: the code point in hex, or "e:" and the error, then "@" and the place in the input after it.
#include <cstdio>
#include <iostream>
#include <string>
#include <vector>
#include "unicode/ucnv.h"
#include "unicode/ucnv_err.h"

int main() {
    std::string line;
    while (std::getline(std::cin, line)) {
        size_t t1 = line.find('\t'), t2 = line.find('\t', t1 + 1);
        std::string name = line.substr(0, t1), callback = line.substr(t1 + 1, t2 - t1 - 1), hex = line.substr(t2 + 1);
        std::vector<char> bytes;
        for (size_t i = 0; i + 1 < hex.size(); i += 2) { bytes.push_back((char)std::stoi(hex.substr(i, 2), nullptr, 16)); }
        UErrorCode error = U_ZERO_ERROR;
        UConverter *converter = ucnv_open(name.c_str(), &error);
        if (U_FAILURE(error)) { std::cout << line << "\t-\n"; continue; }
        if (callback == "0") {
            ucnv_setToUCallBack(converter, UCNV_TO_U_CALLBACK_SKIP, nullptr, nullptr, nullptr, &error);
        } else if (callback == ".") {
            ucnv_setToUCallBack(converter, UCNV_TO_U_CALLBACK_STOP, nullptr, nullptr, nullptr, &error);
        }
        const char *source = bytes.data(), *limit = bytes.data() + bytes.size();
        std::string out;
        for (int calls = 0; calls < 1000; calls++) {
            error = U_ZERO_ERROR;
            UChar32 c = ucnv_getNextUChar(converter, &source, limit, &error);
            char buffer[64];
            if (error == U_INDEX_OUTOFBOUNDS_ERROR) { break; }
            if (U_FAILURE(error)) {
                snprintf(buffer, sizeof buffer, "e:%s@%d", u_errorName(error), (int)(source - bytes.data()));
            } else {
                snprintf(buffer, sizeof buffer, "%x@%d", c, (int)(source - bytes.data()));
            }
            out += (out.empty() ? "" : ",") + std::string(buffer);
        }
        std::cout << line << "\t" << out << "\n";
        ucnv_close(converter);
    }
}

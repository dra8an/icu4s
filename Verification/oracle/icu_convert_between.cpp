// ucnv_convert of ICU4C, in the same form as "icu4s-verify convert-between".
// Standard input: one case on each line, with tabs: the target converter, the source converter, the input in hex.
// Each line of the output: the case, a tab, the output in hex, a tab, the error ("" for none).
#include <cstdio>
#include <iostream>
#include <string>
#include <vector>
#include "unicode/ucnv.h"

int main() {
    std::string line;
    while (std::getline(std::cin, line)) {
        size_t t1 = line.find('\t'), t2 = line.find('\t', t1 + 1);
        std::string to = line.substr(0, t1), from = line.substr(t1 + 1, t2 - t1 - 1), hex = line.substr(t2 + 1);
        std::vector<char> bytes;
        bytes.reserve(1);  // an empty input must not be a null pointer, which ucnv_convert refuses
        for (size_t i = 0; i + 1 < hex.size(); i += 2) { bytes.push_back((char)std::stoi(hex.substr(i, 2), nullptr, 16)); }
        std::vector<char> target(bytes.size() * 8 + 64);
        UErrorCode error = U_ZERO_ERROR;
        int32_t length = ucnv_convert(to.c_str(), from.c_str(), target.data(), (int32_t)target.size(), bytes.data(), (int32_t)bytes.size(), &error);
        std::string out;
        char buffer[8];
        if (U_SUCCESS(error)) {
            for (int32_t i = 0; i < length; i++) { snprintf(buffer, sizeof buffer, "%02x", (unsigned char)target[i]); out += buffer; }
        }
        std::cout << line << "\t" << out << "\t" << (U_FAILURE(error) ? u_errorName(error) : "") << "\n";
    }
}

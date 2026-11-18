// The names of converters with ICU4C, in the same form as "icu4s-verify converter-names".
// Standard input: one name on each line. "*standards" gives the standards, "*all" the canonical names of all converters,
// "*open <name>" the name of the converter that ucnv_open opens (ucnv_getName), or "-", and "ambiguous" for its warning.
// Each line of the output, with tabs between its parts: the name; the canonical name of the converter that it opens
// (ucnv_io_getConverterName, with the retry without "x-"); "1" if more converters have the name; all names of the
// converter (ucnv_getAlias); then for each standard: the preferred name (ucnv_getStandardName), "|", the names in the
// standard (ucnv_openStandardNames), "|", the converter that has the name in the standard (ucnv_getCanonicalName).
// "-" stands for no result, a list has commas between its names.
#include <iostream>
#include <string>
#include "unicode/ucnv.h"
#include "unicode/uenum.h"
#include "unicode/uvernum.h"

#define ucnv_io_getConverterName U_ICU_ENTRY_POINT_RENAME(ucnv_io_getConverterName)
extern "C" const char *ucnv_io_getConverterName(const char *alias, UBool *containsOption, UErrorCode *pErrorCode);

static std::string text(const char *s) { return s == nullptr ? "-" : s; }

int main() {
    std::string name;
    UErrorCode error = U_ZERO_ERROR;
    int standards = ucnv_countStandards();
    while (std::getline(std::cin, name)) {
        std::string out;
        if (name.rfind("*open ", 0) == 0) {
            error = U_ZERO_ERROR;
            UConverter *converter = ucnv_open(name.c_str() + 6, &error);
            UErrorCode openStatus = error;
            out = name + "\t" + (U_FAILURE(error) ? "-" : text(ucnv_getName(converter, &error)));
            if (U_SUCCESS(openStatus)) { out += openStatus == U_AMBIGUOUS_ALIAS_WARNING ? "\tambiguous" : "\t"; }
            ucnv_close(converter);
        } else if (name == "*standards") {
            out = name;
            for (int i = 0; i < standards; i++) { error = U_ZERO_ERROR; out += "\t" + text(ucnv_getStandard((uint16_t)i, &error)); }
        } else if (name == "*all") {
            out = name + "\t";
            error = U_ZERO_ERROR;
            UEnumeration *all = ucnv_openAllNames(&error);
            const char *one;
            bool first = true;
            while ((one = uenum_next(all, nullptr, &error)) != nullptr) { out += (first ? "" : ",") + std::string(one); first = false; }
            uenum_close(all);
        } else {
            error = U_ZERO_ERROR;
            out = name + "\t" + text(ucnv_io_getConverterName(name.c_str(), nullptr, &error));
            error = U_ZERO_ERROR;
            uint16_t count = ucnv_countAliases(name.c_str(), &error);
            out += error == U_AMBIGUOUS_ALIAS_WARNING ? "\t1\t" : "\t0\t";
            for (uint16_t i = 0; i < count; i++) {
                error = U_ZERO_ERROR;
                out += (i ? "," : "") + text(ucnv_getAlias(name.c_str(), i, &error));
            }
            for (int i = 0; i < standards; i++) {
                error = U_ZERO_ERROR;
                const char *standard = ucnv_getStandard((uint16_t)i, &error);
                error = U_ZERO_ERROR;
                out += "\t" + text(ucnv_getStandardName(name.c_str(), standard, &error)) + "|";
                error = U_ZERO_ERROR;
                UEnumeration *list = ucnv_openStandardNames(name.c_str(), standard, &error);
                if (list == nullptr) {
                    out += "-";
                } else {
                    const char *one;
                    bool first = true;
                    while ((one = uenum_next(list, nullptr, &error)) != nullptr) { out += (first ? "" : ",") + std::string(one); first = false; }
                    uenum_close(list);
                }
                error = U_ZERO_ERROR;
                out += "|" + text(ucnv_getCanonicalName(name.c_str(), standard, &error));
            }
        }
        std::cout << out << "\n";
    }
}

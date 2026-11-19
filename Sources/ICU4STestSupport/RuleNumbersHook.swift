// The hook of the numbering systems written by rules (decision 91) for the tests and icu4s-verify: their data set has
// every system, so the hook gives the engine. In an app, the data tool writes this function.

import CICU4SData
import ICU4SRuleNumbers

@_cdecl("icu4s_rule_numbers_hook")
public func icu4sRuleNumbersHook() -> icu4s_rule_numbers_function? {
    icu4s_rule_numbers_format
}

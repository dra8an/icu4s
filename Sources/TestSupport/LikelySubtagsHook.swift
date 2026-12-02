// The hook of the likely regions (overnight T5) for the tests and icu4s-verify: their data set has them, so the hook
// gives the engine. In an app, the data tool writes this function.

import CData
@_spi(DataHooks) import LikelySubtags

@_cdecl("icu4s_likely_subtags_hook")
public func icu4sLikelySubtagsHook() -> icu4s_likely_region_function? {
    icu4s_likely_region
}

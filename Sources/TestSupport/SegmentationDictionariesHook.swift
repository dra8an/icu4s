// The hook of the dictionaries of word and line breaking (overnight T6) for the tests and icu4s-verify: their data set has
// them all, so the hook gives the engine, with the engine of Chinese and Japanese and the NFKC tables of the loaded data. In
// an app, the data tool writes this function.

import CData
@_spi(DataHooks) import SegmentationDictionaries
@_spi(DataHooks) import SegmentationDictionariesCJ

@_cdecl("icu4s_dictionary_breaks_hook")
public func icu4sDictionaryBreaksHook() -> icu4s_dictionary_breaks_function? {
    { table, locales, text, count, start, end, breaks, capacity in
        let nfkc = full.compatibilityNormalization
        return icu4s_dictionary_breaks(table, locales, icu4s_cj_dictionary_breaks, nfkc.canonical, nfkc.compat, text, count, start, end, breaks, capacity)
    }
}

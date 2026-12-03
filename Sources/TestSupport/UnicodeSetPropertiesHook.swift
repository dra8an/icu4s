// The hook of the sets of property queries (overnight T13), for the tests: the evaluator of UnicodePropertySource,
// with the properties of the loaded data (PropertySourceHook.swift).

import CData
import UnicodePropertySource

@_cdecl("icu4s_unicodeset_properties_hook")
public func icu4sUnicodeSetPropertiesHook() -> UnsafeRawPointer? { icu4s_unicodeset_properties() }

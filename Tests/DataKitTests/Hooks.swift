// The hooks that the library calls and that an app's data defines (decisions 91, 144), for the tests of DataKit, which
// links the library to resolve patterns and never calls them: no rule-based numbering systems, no properties.

import CData

@_cdecl("icu4s_rule_numbers_hook")
public func icu4sRuleNumbersHook() -> icu4s_rule_numbers_function? { nil }

nonisolated(unsafe) private let noLocales = UnsafeMutablePointer<UInt8>.allocate(capacity: 1)

@_cdecl("icu4s_stateful_converters_hook")
public func icu4sStatefulConvertersHook() -> icu4s_stateful_converter_function? { nil }

@_cdecl("icu4s_unicodeset_properties_hook")
public func icu4sUnicodeSetPropertiesHook() -> UnsafeRawPointer? { nil }

@_cdecl("icu4s_unicode_converters_hook")
public func icu4sUnicodeConvertersHook() -> icu4s_unicode_converter_function? { nil }

@_cdecl("icu4s_zone_names_hook")
public func icu4sZoneNamesHook() -> UnsafeRawPointer? { nil }

@_cdecl("icu4s_property_source_hook")
public func icu4sPropertySourceHook() -> icu4s_property_list { icu4s_property_list(count: 0, tables: nil, locales: noLocales) }

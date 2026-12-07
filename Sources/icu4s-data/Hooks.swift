// The hooks that the library calls and that an app's data defines (decisions 91, 144). The tool links the library to
// resolve patterns (DataKit/Patterns.swift) and never calls them: no rule-based numbering systems, no properties.

import CData

/// The hook of the rule-based numbering systems, for the tool: none.
@_cdecl("icu4s_rule_numbers_hook")
public func icu4sRuleNumbersHook() -> icu4s_rule_numbers_function? { nil }

/// The hook of the converters with states, for the tool: none.
@_cdecl("icu4s_stateful_converters_hook")
public func icu4sStatefulConvertersHook() -> icu4s_stateful_converter_function? { nil }

/// The hook of the dictionaries of word and line breaking, for the tool: none.
@_cdecl("icu4s_dictionary_breaks_hook")
public func icu4sDictionaryBreaksHook() -> icu4s_dictionary_breaks_function? { nil }

/// The hook of the likely regions, for the tool: none.
@_cdecl("icu4s_likely_subtags_hook")
public func icu4sLikelySubtagsHook() -> icu4s_likely_region_function? { nil }

nonisolated(unsafe) private let noLocales = UnsafeMutablePointer<UInt8>.allocate(capacity: 1)

/// The hook of the sets of property queries of patterns made at run time (overnight T13), for the tool: none (the tool
/// resolves patterns with a PropertySource of its own, DataKit's Patterns.swift).
@_cdecl("icu4s_unicodeset_properties_hook")
public func icu4sUnicodeSetPropertiesHook() -> UnsafeRawPointer? { nil }

/// The hook of the forms of Unicode by name (overnight T18), for the tool: none (DataKit links UnicodeConverters itself).
@_cdecl("icu4s_unicode_converters_hook")
public func icu4sUnicodeConvertersHook() -> icu4s_unicode_converter_function? { nil }

/// The hook of the names of time zones (overnight T17), for the tool: none.
@_cdecl("icu4s_zone_names_hook")
public func icu4sZoneNamesHook() -> UnsafeRawPointer? { nil }

/// The hook of the shipped properties, for the tool: none, with an empty list of locales.
@_cdecl("icu4s_property_source_hook")
public func icu4sPropertySourceHook() -> icu4s_property_list { icu4s_property_list(count: 0, tables: nil, locales: noLocales) }

// The hook of the forms of Unicode by name (overnight T18), for the tests: the opener of the product UnicodeConverters.

import CData
@_spi(DataHooks) import UnicodeConverters

@_cdecl("icu4s_unicode_converters_hook")
public func icu4sUnicodeConvertersHook() -> icu4s_unicode_converter_function? { icu4s_unicode_converter }

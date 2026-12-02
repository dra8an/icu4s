// The hook of the converters with states (overnight T11) for the tests and icu4s-verify, which link all of them. In an
// app, the data tool writes this function.

import CData
@_spi(DataHooks) import StatefulConverters

@_cdecl("icu4s_stateful_converters_hook")
public func icu4sStatefulConvertersHook() -> icu4s_stateful_converter_function? {
    icu4s_stateful_converter
}

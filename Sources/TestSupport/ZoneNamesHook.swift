// The hook of the names of time zones (overnight T17), for the tests: the writer of the product TimeZoneNames.

import CData
import TimeZoneNames

@_cdecl("icu4s_zone_names_hook")
public func icu4sZoneNamesHook() -> UnsafeRawPointer? { icu4s_zone_names() }

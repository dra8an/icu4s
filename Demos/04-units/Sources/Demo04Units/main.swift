// Units: conversion and mixed units (Demos/build.py; decision 180).
import Core
import Numbers
import Units

let kmh = UnitConversion.tables.convert(100, from: "mile-per-hour", to: "kilometer-per-hour")!
print(UnitsFormatter(unit: "kilometer-per-hour", locale: .de).format(DecimalNumber(kmh, precision: .roundTrip)!.rounded(at: -1)))
print(UnitsFormatter(unit: "liter", width: .long, locale: .de).format(DecimalNumber(2)))
print(UnitFormat.tables.format(measures: [(5, "foot"), (10, "inch")], inLocaleIdentifier: "en") ?? "?")

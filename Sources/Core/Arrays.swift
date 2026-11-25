// An array of one value repeated, made without the run-time lookup of its type (S2, 2026-11-24).

/// `count` copies of `value`: an empty array with reserved room, then appends. `Array(repeating:count:)` of an element
/// type that the standard library prespecializes (Int, UInt8, Bool, ...) looks the array's type up at run time on every
/// call (about 40 ns); this does not. Emitted into the modules that use it: a package function of Core would be in every
/// app.
@_alwaysEmitIntoClient
package func filledArray<Element>(_ value: Element, count: Int) -> [Element] {
    var array: [Element] = []
    array.reserveCapacity(count)
    for _ in 0..<count { array.append(value) }
    return array
}

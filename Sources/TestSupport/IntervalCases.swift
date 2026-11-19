// The pairs of points in time of the date interval comparison: the same list as Verification/oracle/icu_date_intervals.cpp.

/// Milliseconds from 1970. 2007-01-10 10:10:10.123 UTC, and points that differ from it from the millisecond to the era;
/// the last pair has the later point first.
public let intervalPairs: [(from: Double, to: Double)] = {
    let base = 1_168_423_810_123.0, hour = 3_600_000.0, day = 86_400_000.0
    return [(base, base), (base, base + 400), (base, base + 5000), (base, base + 600_000), (base, base + 3 * hour),
            (base, base + 12 * hour), (base, base + 3 * day), (base, base + 40 * day), (base, base + 400 * day),
            (-62_198_755_200_000, base), (base + 40 * day, base)]
}()

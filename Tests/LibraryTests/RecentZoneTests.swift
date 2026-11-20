// The zone rules from a year on (decision 115): a zone that the data has only from 2020 gives the same offsets as with
// all its history, from 1 January 2020 on; before it, it says that it has no rules.

import Testing
import DataKit
import ICU4S
import TestSupport

@Suite struct RecentZoneTests {
    @Test func sameOffsetsFrom2020() throws {
        let fullPack = LoadedData.full
        var requests: [String: CutRequest] = [:]
        requests["zones/rules"] = CutRequest(locales: [], zones: [])
        requests["zones/rules"]!.recentZones = ["*"]
        requests["zones/names"] = CutRequest(locales: [], zones: [])
        let (cut, _) = fullPack.data.cut(requests)
        let recent = try LoadedData(cut)
        let start = 1_577_836_800.0   // 2020-01-01 00:00 UTC
        var wrong: [String] = [], cutZones = 0
        for identifier in fullPack.timeZones.identifiers {
            let all = try #require(fullPack.timeZones.zone(identifier: identifier))
            let short = try #require(recent.timeZones.zone(identifier: identifier), "\(identifier)")
            if short.rulesStartSecondsSince1970 != nil {
                cutZones += 1
                #expect(short.rulesStartSecondsSince1970 == start)
                #expect(!short.hasRules(atSecondsSince1970: start - 1) && short.hasRules(atSecondsSince1970: start))
            }
            // Every 6 hours for 20 years.
            var seconds = start
            while seconds < start + 20 * 365.25 * 86_400 {
                if all.offset(atSecondsSince1970: seconds) != short.offset(atSecondsSince1970: seconds) {
                    wrong.append("\(identifier) \(Int(seconds))")
                    break
                }
                seconds += 6 * 3600
            }
        }
        #expect(wrong.isEmpty, "\(wrong.prefix(10))")
        #expect(cutZones > 300)
        let size = try cut.tables["zones/rules"]!.bytes(cut.locales).count
        #expect(size < 30_000, "\(size)")
    }
}

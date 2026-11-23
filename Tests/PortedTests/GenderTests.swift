// ICU4C's tests of GenderInfo (test/intltest/genderinfotest.cpp: TestGetListGender, TestFallback) on the module Genders (ListGender, decision 156).
// The gender of 18 lists in every locale is compared with ICU4C by Scripts/verify-icu4c.sh gender.

import Testing
import Core
import Genders
import TestSupport

@Suite struct GenderInfoTest {
    @Test func TestGetListGender() {
        let neutral = ListGender(style: .neutral), mixed = ListGender(style: .mixedNeutral), taints = ListGender(style: .maleTaints)
        for info in [neutral, mixed, taints] {
            #expect(info.gender(of: []) == .other)
            #expect(info.gender(of: [.male]) == .male && info.gender(of: [.female]) == .female && info.gender(of: [.other]) == .other)
        }
        #expect(neutral.gender(of: [.male, .male]) == .other && neutral.gender(of: [.female, .female]) == .other)
        #expect(mixed.gender(of: [.male, .male]) == .male && mixed.gender(of: [.female, .female]) == .female && mixed.gender(of: [.male, .female]) == .other)
        #expect(taints.gender(of: [.male, .female]) == .male && taints.gender(of: [.female, .female]) == .female && taints.gender(of: [.female, .other]) == .male)
    }

    @Test func TestFallback() {
        #expect(full.genderData.listGender(inLocaleIdentifier: "xx").style == .neutral)
        #expect(full.genderData.listGender(inLocaleIdentifier: "fr-CA").style == .maleTaints)
        #expect(full.genderData.listGender(inLocaleIdentifier: "el-GR").style == .mixedNeutral)
        #expect(full.genderData.listGender(inLocaleIdentifier: "zh-Hant-TW").style == .maleTaints)
    }
}

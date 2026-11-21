// ICU4C's tests of GenderInfo (test/intltest/genderinfotest.cpp: TestGetListGender, TestFallback) on the module Gender.
// The gender of 18 lists in every locale is compared with ICU4C by Scripts/verify-icu4c.sh gender.

import Testing
import Core
import Gender
import TestSupport

@Suite struct GenderInfoTest {
    @Test func TestGetListGender() {
        let neutral = GenderInfo(style: .neutral), mixed = GenderInfo(style: .mixedNeutral), taints = GenderInfo(style: .maleTaints)
        for info in [neutral, mixed, taints] {
            #expect(info.listGender([]) == .other)
            #expect(info.listGender([.male]) == .male && info.listGender([.female]) == .female && info.listGender([.other]) == .other)
        }
        #expect(neutral.listGender([.male, .male]) == .other && neutral.listGender([.female, .female]) == .other)
        #expect(mixed.listGender([.male, .male]) == .male && mixed.listGender([.female, .female]) == .female && mixed.listGender([.male, .female]) == .other)
        #expect(taints.listGender([.male, .female]) == .male && taints.listGender([.female, .female]) == .female && taints.listGender([.female, .other]) == .male)
    }

    @Test func TestFallback() {
        #expect(full.genderData.genderInfo(inLocaleIdentifier: "xx").style == .neutral)
        #expect(full.genderData.genderInfo(inLocaleIdentifier: "fr-CA").style == .maleTaints)
        #expect(full.genderData.genderInfo(inLocaleIdentifier: "el-GR").style == .mixedNeutral)
        #expect(full.genderData.genderInfo(inLocaleIdentifier: "zh-Hant-TW").style == .maleTaints)
    }
}

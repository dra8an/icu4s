// ICU4C's tests of SelectFormat (test/intltest/selfmts.cpp) and ChoiceFormat (test/intltest/tchcfmt.cpp), with ICU4C's
// names and expected values (the fallback of the run, 2026-11-25). icu4s has no standalone SelectFormat or ChoiceFormat
// (decision 139): their patterns run here as select and choice arguments of a MessageFormat. What only the standalone
// formats do is left out: the text of a sub-message returned without formatting its arguments, the refusal of an
// invalid keyword in format (a message selects "other"), toPattern, operator==, and the limits and closures as arrays.

import Testing
import Core
import MessageFormats
import TestSupport

private func message(_ pattern: String) throws -> MessageFormat {
    try full.messageFormatData.messageFormat(pattern, inLocaleIdentifier: "en", calendars: allCalendars, fallback: allCalendars[0], offsetFromUTC: 0)
}

private func same(_ a: String, _ b: String) -> Bool { a.unicodeScalars.elementsEqual(b.unicodeScalars) }

@Suite struct SelectFormatTest {
    @Test func selectFormatUnitTest() throws {
        // Syntax errors.
        for pattern in ["odd{foo}", "*odd{foo} other{bar}", "odd{foo},other{bar}", "od d{foo} other{bar}", "odd{foo}{foobar}other{foo}",
                        "odd{foo1}other{{foo2}", "odd{fo{o1}other{foo2}}"] {
            #expect(throws: (any Error).self, "\(pattern)") { _ = try message("{0,select,\(pattern)}").format([.string("odd")]) }
        }
        // "odd{foo1}other{foo2}}" is an error of the standalone SelectFormat; in a message the last "}" is text after the
        // argument (ICU4C's MessageFormat: "foo1}").
        #expect(same(try message("{0,select,odd{foo1}other{foo2}}}").format([.string("odd")]), "foo1}"))
        // The first of duplicate keywords.
        #expect(same(try message("{0,select,odd{foo} odd{bar} other{foobar}}").format([.string("odd")]), "foo"))
        #expect(same(try message("{0,select,odd{foo} other{bar} other{foobar}}").format([.string("other")]), "bar"))
        // The sub-message chosen for 3 keywords.
        let cases: [(String, [String])] = [("fem {femValue} other{even}", ["femValue", "even", "even"]),
                                           ("other{odd or even}", ["odd or even", "odd or even", "odd or even"])]
        for (pattern, expected) in cases {
            let format = try message("{0,select,\(pattern)}")
            for (keyword, result) in zip(["fem", "other", "odd"], expected) {
                #expect(same(try format.format([.string(keyword)]), result), "\(pattern) \(keyword)")
            }
        }
        // ICU4C's patterns 3 and 4, with their arguments formatted (as in a message).
        let numbers = try message("{1,select,odd{The number {0, number, integer} is odd.}other{The number {0, number, integer} is even.}}")
        #expect(same(try numbers.format([.int(3), .string("odd")]), "The number 3 is odd."))
        #expect(same(try numbers.format([.int(4), .string("other")]), "The number 4 is even."))
    }
}

@Suite struct TestChoiceFormat {
    /// The choice of "There {0} on {1}" with -1, 0, 1, 2 and 3 files (ICU4C sets a ChoiceFormat and a NumberFormat into
    /// the message; here they are its choice and number arguments).
    @Test func TestComplexExample() throws {
        let format = try message("There {0,choice,-1#are corrupted files|0#are no files|1#is one file|2#are {2,number} files} on {1}")
        let expected = ["There are corrupted files on Disk_A", "There are no files on Disk_A", "There is one file on Disk_A",
                        "There are 2 files on Disk_A", "There are 3 files on Disk_A"]
        for (i, text) in zip(-1...3, expected) {
            #expect(same(try format.format([.int(i), .string("Disk_A"), .int(i)]), text), "\(i)")
        }
    }

    /// Open, half-open and closed intervals: which one a number from -0.5 to 5.5 falls in.
    @Test func TestClosures() throws {
        let format = try message("{0,choice,0#,1)|1#[1,2]|2<(2,3]|3<(3,4)|4#[4,5)|5#[5,}")
        let expected = [",1)", ",1)", ",1)", "[1,2]", "[1,2]", "[1,2]", "(2,3]", "(2,3]", "(3,4)", "[4,5)", "[4,5)", "[5,", "[5,"]
        for (j, ix) in stride(from: -5, through: 55, by: 5).enumerated() {
            let x = Double(ix) / 10
            #expect(same(try format.format([.double(x)]), expected[j]), "\(x)")
        }
    }

    /// "0.0#a|1.0#b|1.0<c" isolates 1.0: a just below it, b at it, c just above it.
    @Test func TestPatterns() throws {
        let format = try message("{0,choice,0.0#a|1.0#b|1.0<c}")
        #expect(same(try format.format([.double(1.0 - 1e-9)]), "a"))
        #expect(same(try format.format([.double(1.0)]), "b"))
        #expect(same(try format.format([.double(1.0 + 1e-9)]), "c"))
    }
}

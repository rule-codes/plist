import Plist
import Testing

@Suite
struct `Plist.Text Tests` {
    @Test(arguments: [
        ("a = 1;", Plist.Value.dictionary([("a", "1")])),
        ("{a = b;}", .dictionary([("a", "b")])),
        ("{ a = (1, 2); }", .dictionary([("a", .array(["1", "2"]))])),
        ("\"a\" = \"b\";", .dictionary([("a", "b")])),
        ("{}", .dictionary([])),
        ("(a)", .array(["a"])),
        ("(a,)", .array(["a"])),
        ("()", .array([])),
        ("a", "a"),
        ("  ", .dictionary([])),
        ("{a;}", .dictionary([("a", "a")])),
        ("{a = 1; a = 2;}", .dictionary([("a", "2")])),
        ("// c\n/* d */ {a = <0fbd 77>;}", .dictionary([("a", .data([0x0F, 0xBD, 0x77]))])),
        ("'\\t\\101\\200\\U263A\\\"'", "\tA\u{A0}☺\""),
    ])
    func `old-style text is read`(text: String, value: Plist.Value) throws {
        #expect(try Plist.parse(Array(text.utf8)).value == value)
    }

    @Test(arguments: [
        "", "a b", "{a = b}", "a = 1", "(,a)", "(a;)", "{a=b;} x", "{a=b;}}", "<0f0>", "<0 1>", "\"a", "é", "@", "a x = y;",
        Swift::String(repeating: "(", count: 100_000),
    ])
    func `damaged old-style text is refused`(text: String) {
        #expect(throws: Plist.Error.unknownFormat) {
            try Plist.parse(Array(text.utf8))
        }
    }

    @Test(arguments: [true, false])
    func `old-style text in UTF-16 is read`(isBig: Bool) throws {
        let body = "{a = \"é\";}".utf16.flatMap { unit in
            isBig ? [UInt8(unit >> 8), UInt8(unit & 0xFF)] : [UInt8(unit & 0xFF), UInt8(unit >> 8)]
        }
        let mark: [UInt8] = isBig ? [0xFE, 0xFF] : [0xFF, 0xFE]
        let expected = Plist.Value.dictionary([("a", "é")])
        #expect(try Plist.parse(body).value == expected)
        #expect(try Plist.parse(mark + body).value == expected)
    }
}

extension `Plist.Text Tests` {
    @Test(arguments: [
        (#""\a\b\f\n\r\v\t""#, "\u{07}\u{08}\u{0C}\n\r\u{0B}\t"),
        (#""\18\0601\U41g\U263a0""#, "\u{01}8" + "01" + "Ag" + "☺0"),
        (#""\q\\\é""#, "q\\é"),
        ("\"a'b\"", "a'b"),
        ("'a\u{1F600}'", "a\u{1F600}"),
    ])
    func `quoted text is read`(text: String, value: String) throws {
        #expect(try Plist.parse(Array(text.utf8)).value == .string(value))
    }

    @Test(arguments: [
        ("// c\u{2028}a", Plist.Value.string("a")),
        ("/* * / */a /**/", "a"),
        ("a // c", "a"),
        ("/a/b", "/a/b"),
        ("a /* open", "a"),
        ("{ a = b ; \n c = ( d , e ) ; } ", .dictionary([("a", "b"), ("c", .array(["d", "e"]))])),
        ("< 0f\tBD >", .data([0x0F, 0xBD])),
        ("(<09afAF>)", .array([.data([0x09, 0xAF, 0xAF])])),
        ("a = b; 'c", .dictionary([("a", "b")])),
        ("a ; b ;", .dictionary([("a", "a"), ("b", "b")])),
    ])
    func `space and comments are skipped`(text: String, value: Plist.Value) throws {
        #expect(try Plist.parse(Array(text.utf8)).value == value)
    }

    @Test(arguments: ["\"a\\", "(<0", "(<0g>)", "(<0:>)", "(</0>)", "(<@0>)", "(<G0>)", "(<`0>)", "(<\u{FF10}0>)", "{a = b;", "(a b)", "\"", "{a b}"])
    func `text that ends or breaks early is refused`(text: String) {
        #expect(throws: Plist.Error.unknownFormat) { try Plist.parse(Array(text.utf8)) }
    }

    @Test(arguments: [#""\Ud800""#, #""\Udc00a""#, #"a = b; "\Ud800" = c;"#])
    func `text with half a surrogate pair is refused`(text: String) {
        #expect(throws: Plist.Error.invalidString) { try Plist.parse(Array(text.utf8)) }
    }

    @Test
    func `UTF-16 of an odd length is refused`() {
        #expect(throws: Plist.Error.unknownFormat) { try Plist.parse([0xFE, 0xFF, 0, 0x61, 0]) }
    }
}

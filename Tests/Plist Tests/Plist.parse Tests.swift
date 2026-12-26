import Plist
import Testing

@Suite
struct `Plist.parse Tests` {
    private static func document(_ body: String) -> String {
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<plist version=\"1.0\">\(body)</plist>"
    }

    private static func read(_ body: String) throws(Plist.Error) -> Plist.Value {
        try Plist.parse(Array(document(body).utf8)).value
    }

    @Test
    func `XML with a UTF-8 byte-order mark is read`() throws {
        let bytes: [UInt8] = [0xEF, 0xBB, 0xBF] + Array(Self.document("<string>é</string>").utf8)
        #expect(try Plist.parse(bytes).value == "é")
    }

    @Test(arguments: [true, false], ["UTF-8", "UTF-16"])
    func `XML in UTF-16 with its mark is read`(isBig: Bool, declared: String) throws {
        let text = "<?xml version=\"1.0\" encoding=\"\(declared)\"?><plist><string>é</string></plist>"
        let body = text.utf16.flatMap { unit in
            isBig ? [UInt8(unit >> 8), UInt8(unit & 0xFF)] : [UInt8(unit & 0xFF), UInt8(unit >> 8)]
        }
        let mark: [UInt8] = isBig ? [0xFE, 0xFF] : [0xFF, 0xFE]
        #expect(try Plist.parse(mark + body).value == "é")
    }

    @Test
    func `XML that declares ISO 8859-1 is read as such`() throws {
        let opening = "<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?><plist><string>"
        let bytes = Array(opening.utf8) + [0xE9] + Array("</string></plist>".utf8)
        #expect(try Plist.parse(bytes).value == "é")
    }

    @Test(arguments: [
        ("0x1F", Int128(31)), ("-0x10", -16), ("0X1f", 31), (" 5", 5), ("- 5", -5), ("+5", 5), ("010", 10),
        ("9223372036854775808", 9_223_372_036_854_775_808), ("18446744073709551615", 18_446_744_073_709_551_615),
        ("0xFFFFFFFFFFFFFFFF", 18_446_744_073_709_551_615), ("-9223372036854775808", -9_223_372_036_854_775_808),
    ])
    func `an integer is read`(written: String, value: Int128) throws {
        #expect(try Self.read("<integer>\(written)</integer>") == .integer(value))
    }

    @Test(arguments: ["", "5 ", "0x", "--5", "-+5", "18446744073709551616", "-9223372036854775809", "٥"])
    func `an integer is refused`(written: String) {
        #expect(throws: Plist.Error.self) {
            try Self.read("<integer>\(written)</integer>")
        }
    }

    @Test(arguments: [Int128(9_223_372_036_854_775_808), 18_446_744_073_709_551_615, -9_223_372_036_854_775_808])
    func `a wide integer survives both formats`(value: Int128) throws {
        let plist = Plist(.integer(value))
        #expect(try Plist.parse(plist.serialize(format: .binary)) == plist)
        #expect(try Plist.parse(plist.serialize(format: .xml)) == plist)
    }

    @Test
    func `data with trailing bits that are not zero is read`() throws {
        #expect(try Self.read("<data>AQJ=</data>") == .data([1, 2]))
        #expect(try Self.read("<data>\n\tAQI=\n</data>") == .data([1, 2]))
    }

    @Test(arguments: ["AQI", "AQ!I=", "AQI=AQI=", "A"])
    func `data outside RFC 4648 is refused`(written: String) {
        #expect(throws: Plist.Error.invalidBase64Data) {
            try Self.read("<data>\(written)</data>")
        }
    }

    @Test(arguments: [
        ">\n<dict></dict>", "<dict></dict>\n{", "<array>x</array>", "<dict>x<key>a</key><true/></dict>",
        "<array><![CDATA[ ]]></array>", "<true>x</true>", "<true> </true>", "<string>a<b/></string>", "<array/><array/>",
        "<real>0x1p4</real>", "<real>1.5 </real>", "<real>-nan</real>",
    ])
    func `XML that is no property list is refused`(body: String) {
        #expect(throws: Plist.Error.self) {
            try Self.read(body)
        }
    }

    @Test(arguments: [(" 1.5", 1.5), (".5", 0.5), ("5.", 5.0), ("+1", 1.0), ("1e3", 1000.0), ("-Infinity", -Double.infinity)])
    func `a real is read`(written: String, value: Double) throws {
        #expect(try Self.read("<real>\(written)</real>") == .real(value))
    }

    @Test
    func `a later key replaces an earlier one`() throws {
        let value = try Self.read("<dict><key>a</key><true/><key>a</key><false/></dict>")
        #expect(value == .dictionary([("a", false)]))
    }

    @Test
    func `a property list without its plist element is read`() throws {
        #expect(try Plist.parse(Array("<dict/>".utf8)).value == .dictionary([]))
        #expect(try Plist.parse(Array("<string>a</string>".utf8)).value == "a")
    }
}

extension `Plist.parse Tests` {
    private static func binary(_ objects: [[UInt8]]) -> [UInt8] {
        var bytes = Array("bplist00".utf8)
        var offsets: [UInt8] = []
        for object in objects {
            offsets.append(UInt8(bytes.count))
            bytes += object
        }
        let table = UInt8(bytes.count)
        bytes += offsets
        bytes += [0, 0, 0, 0, 0, 0, 1, 1]
        for field in [UInt8(objects.count), 0, table] {
            bytes += [0, 0, 0, 0, 0, 0, 0, field]
        }
        return bytes
    }

    @Test(arguments: [
        [[0x0F]],
        [[0x60]],
        [[0x52, 0x61]],
        [[0xAF, 0x13, 0x0F, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]],
        [[0x6F, 0x13, 0x0F, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]],
    ])
    func `a damaged binary object is refused`(objects: [[UInt8]]) {
        #expect(throws: Plist.Error.self) {
            try Plist.parse(Self.binary(objects))
        }
    }

    @Test
    func `bytes between the offset table and the trailer are refused`() {
        var bytes = Self.binary([[0x09]])
        bytes.insert(0, at: bytes.count - 32)
        #expect(throws: Plist.Error.invalidTrailer) {
            try Plist.parse(bytes)
        }
    }

    @Test
    func `a one-byte string is read byte for byte`() throws {
        #expect(try Plist.parse(Self.binary([[0x51, 0xD6]])).value == "Ö")
    }

    @Test
    func `the first of two equal keys in a binary dictionary stands`() throws {
        let bytes = Self.binary([[0xD2, 1, 1, 2, 3], [0x51, 0x6B], [0x51, 0x31], [0x51, 0x32]])
        #expect(try Plist.parse(bytes).value == .dictionary([("k", "1")]))
    }
}

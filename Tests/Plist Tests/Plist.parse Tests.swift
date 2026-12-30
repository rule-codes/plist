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
        binary(body: objects.flatMap(\.self), offsets: offsets(of: objects))
    }

    private static func offsets(of objects: [[UInt8]]) -> [Int] {
        var offsets: [Int] = []
        var next = 8
        for object in objects {
            offsets.append(next)
            next += object.count
        }
        return offsets
    }

    private static func binary(
        body: [UInt8],
        offsets: [Int],
        width: UInt8 = 1,
        referenceWidth: UInt8 = 1,
        objects: UInt64? = nil,
        top: UInt64 = 0,
        table: UInt64? = nil
    ) -> [UInt8] {
        func field(_ value: UInt64, _ width: UInt8) -> [UInt8] {
            (0..<width).reversed().map { UInt8(truncatingIfNeeded: value >> (UInt64($0) * 8)) }
        }
        var bytes = Array("bplist00".utf8)
        bytes += body
        for offset in offsets {
            bytes += field(UInt64(offset), width)
        }
        bytes += [0, 0, 0, 0, 0, 0, width, referenceWidth]
        bytes += field(objects ?? UInt64(offsets.count), 8)
        bytes += field(top, 8)
        bytes += field(table ?? UInt64(body.count + 8), 8)
        return bytes
    }

    @Test(
        arguments: [
            ([[0x22, 0x3F, 0xC0, 0, 0]], Plist.Value.real(1.5)),
            ([[0x33, 0x41, 0, 0, 0, 0, 0, 0, 0]], .date(131_072)),
            ([[0x12, 0, 1, 0, 0]], .integer(65_536)),
            ([[0x14] + [UInt8](repeating: 0xFF, count: 15) + [0xFE]], .integer(-2)),
            ([[0x14, 0, 0, 0, 0, 0, 0, 0, 0, 0xFF, 0, 0, 0, 0, 0, 0, 0]], .integer(0xFF00_0000_0000_0000)),
            ([[0x4F, 0x10, 1, 7]], .data([7])),
            ([[0x4F, 0x13, 0, 0, 0, 0, 0, 0, 0, 1, 7]], .data([7])),
            ([[0x62, 0, 0x61, 0x26, 0x3A]], "a☺"),
            ([[0xA2, 1, 1], [0xA1, 2], [0x08]], .array([.array([false]), .array([false])])),
        ] as [([[UInt8]], Plist.Value)]
    )
    func `a binary object is read`(objects: [[UInt8]], value: Plist.Value) throws {
        #expect(try Plist.Binary.parse(Self.binary(objects)).value == value)
        #expect(try Plist.Binary.parse(Self.binary(objects).dropFirst(0)).value == value)
    }

    @Test(
        arguments: [
            ([[0x15]], Plist.Error.integerOverflow),
            ([[0x14] + [UInt8](repeating: 0xFF, count: 8) + [UInt8](repeating: 0, count: 8)], .integerOverflow),
            ([[0x4F, 0x55]], .invalidObjectType(0x55)),
            ([[0x4F, 0x14]], .integerOverflow),
            ([[0x4F, 0x10, 200]], .unexpectedEndOfData),
            ([[0x4E]], .unexpectedEndOfData),
            ([[0x6F, 0x10, 30]], .unexpectedEndOfData),
            ([[0xA1, 1]], .invalidObjectReference(1)),
            ([[0xD1, 1, 1], [0x08]], .typeMismatch(expected: "string key", got: "non-string")),
            ([[0xA1, 1], [0xA1, 0]], .circularReference),
        ] as [([[UInt8]], Plist.Error)]
    )
    func `a damaged binary object is refused with its cause`(objects: [[UInt8]], error: Plist.Error) {
        #expect(throws: error) { try Plist.Binary.parse(Self.binary(objects)) }
    }

    @Test
    func `a length may not pass the bytes of the file`() throws {
        let long = [0x4F, 0x10, 60] + [UInt8](repeating: 1, count: 60)
        #expect(try Plist.Binary.parse(Self.binary([long])).data?.count == 60)
        let whole = Self.binary([[0xAF, 0x10, 45, 200]])
        #expect(whole.count == 45)
        #expect(throws: Plist.Error.invalidObjectReference(200)) { try Plist.Binary.parse(whole) }
        #expect(throws: Plist.Error.unexpectedEndOfData) { try Plist.Binary.parse(Self.binary([[0xAF, 0x10, 46, 200]])) }
    }

    @Test
    func `a damaged offset table is refused with its cause`() throws {
        func parse(_ bytes: [UInt8]) throws(Plist.Error) -> Plist.Value { try Plist.Binary.parse(bytes).value }
        #expect(try parse(Self.binary(body: [0x09], offsets: [8], width: 8, referenceWidth: 8)) == true)
        #expect(throws: Plist.Error.invalidTrailer) { try parse(Self.binary(body: [0x09], offsets: [8], width: 9)) }
        #expect(throws: Plist.Error.invalidTrailer) { try parse(Self.binary(body: [0x09], offsets: [8], referenceWidth: 0)) }
        #expect(throws: Plist.Error.invalidTrailer) { try parse(Self.binary(body: [0x09], offsets: [8], top: 1)) }
        #expect(throws: Plist.Error.invalidTrailer) { try parse(Self.binary(body: [], offsets: [7])) }
        #expect(throws: Plist.Error.invalidTrailer) { try parse(Self.binary(body: [0x09], offsets: [9])) }
        #expect(throws: Plist.Error.invalidObjectReference(0)) { try parse(Self.binary(body: [0x09], offsets: [7])) }
        #expect(throws: Plist.Error.integerOverflow) { try parse(Self.binary(body: [0x09], offsets: [8], objects: 1 << 63)) }
        #expect(throws: Plist.Error.integerOverflow) { try parse(Self.binary(body: [0x09], offsets: [8], table: 1 << 63)) }
        #expect(throws: Plist.Error.integerOverflow) {
            try parse(Self.binary(body: [0x09], offsets: [8], width: 8, referenceWidth: 8, objects: 1 << 62))
        }
        #expect(throws: Plist.Error.integerOverflow) {
            try parse(Self.binary(body: [0x09], offsets: [8], width: 8, table: .max >> 1))
        }
    }

    @Test
    func `counts and offsets may fill their widths and not pass them`() throws {
        let objects = [[UInt8]](repeating: [0x09], count: 255)
        #expect(try Plist.Binary.parse(Self.binary(body: objects.flatMap(\.self), offsets: Array(8..<263), width: 2)).value == true)
        #expect(throws: Plist.Error.invalidTrailer) {
            try Plist.Binary.parse(Self.binary(body: Array(repeating: 0x09, count: 256), offsets: Array(8..<264), width: 2))
        }
        #expect(try Plist.Binary.parse(Self.binary(body: Array(repeating: 0x09, count: 247), offsets: [8])).value == true)
        #expect(throws: Plist.Error.invalidTrailer) {
            try Plist.Binary.parse(Self.binary(body: Array(repeating: 0x09, count: 248), offsets: [8]))
        }
    }

    @Test
    func `bytes too short for a header or a trailer are refused`() {
        #expect(throws: Plist.Error.invalidMagic) { try Plist.Binary.parse(Array("bplist0".utf8)) }
        #expect(throws: Plist.Error.invalidTrailer) { try Plist.Binary.parse(Array("bplist00".utf8)) }
        #expect(throws: Plist.Error.invalidTrailer) { try Plist.Binary.parse(Array("bplist00".utf8) + [UInt8](repeating: 1, count: 23)) }
        #expect(throws: Plist.Error.invalidTrailer) { try Plist.Binary.parse(Array("bplist00".utf8) + [UInt8](repeating: 0, count: 24)) }
        #expect(throws: Plist.Error.unsupportedVersion("4949")) { try Plist.Binary.parse(Array("bplist11".utf8)) }
    }

    private static func chain(_ levels: Int, below others: [[UInt8]] = []) -> [UInt8] {
        let links: [[UInt8]] = (1..<levels).map { [0xA1, UInt8($0 >> 8), UInt8($0 & 0xFF)] }
        let objects = links + [[0xA0]] + others
        return binary(
            body: objects.flatMap(\.self),
            offsets: offsets(of: objects),
            width: 2,
            referenceWidth: 2,
            top: others.isEmpty ? 0 : UInt64(levels)
        )
    }

    @Test
    func `a property list nests 512 levels in each format and no more`() throws {
        func text(_ levels: Int) -> [UInt8] {
            Array((String(repeating: "(", count: levels) + String(repeating: ")", count: levels)).utf8)
        }
        func xml(_ levels: Int) -> String {
            "<plist>" + String(repeating: "<array>", count: levels) + String(repeating: "</array>", count: levels) + "</plist>"
        }
        let deepest = try Plist.parse(text(512))
        #expect(try Plist.parse(Self.chain(512)) == deepest)
        #expect(try Plist.parse(xml: xml(512)) == deepest)
        #expect(try Plist.parse(Array(xml(512).utf8)) == deepest)
        #expect(throws: Plist.Error.unknownFormat) { try Plist.parse(text(513)) }
        #expect(throws: Plist.Error.invalidObjectReference(512)) { try Plist.parse(Self.chain(513)) }
        #expect(throws: Plist.Error.invalidObjectReference(512)) { try Plist.parse(Self.chain(20_000)) }
        #expect(throws: Plist.Error.self) { try Plist.parse(xml: xml(513)) }
        #expect(throws: Plist.Error.self) { try Plist.parse(xml: xml(5_000)) }
        #expect(throws: Plist.Error.self) { try Plist.parse(Array(xml(5_000).utf8)) }
    }

    @Test
    func `an object that is read already counts with all its levels`() throws {
        #expect(try Plist.Binary.parse(Self.chain(511, below: [[0xA2, 0, 0, 0, 0]])).array?.count == 2)
        #expect(throws: Plist.Error.invalidObjectReference(0)) {
            try Plist.Binary.parse(Self.chain(511, below: [[0xA2, 0, 0, 2, 0], [0xA1, 0, 0]]))
        }
        #expect(throws: Plist.Error.invalidObjectReference(0)) {
            let members: [UInt8] = [0xD2, 2, 0, 2, 1, 0, 0, 2, 2]
            _ = try Plist.Binary.parse(Self.chain(511, below: [members, [0x51, 0x61], [0x51, 0x62], [0xA1, 0, 0]]))
        }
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

    @Test(
        arguments: [
            [0x51, 0xD6], [0x51, 0x80], [0x61, 0xD8, 0x00], [0x61, 0xDC, 0x00], [0x62, 0xD8, 0x00, 0x00, 0x61],
            [0x62, 0xDC, 0x00, 0xD8, 0x00],
        ] as [[UInt8]]
    )
    func `a string that breaks its encoding is refused`(object: [UInt8]) {
        #expect(throws: Plist.Error.invalidString) { try Plist.parse(Self.binary([object])) }
        #expect(throws: Plist.Error.invalidString) { try Plist.parse(Self.binary([[0xD1, 1, 2], object, [0x08]])) }
    }

    @Test
    func `a string that keeps its encoding is read`() throws {
        #expect(try Plist.parse(Self.binary([[0x51, 0x7F]])).value == "\u{7F}")
        #expect(try Plist.parse(Self.binary([[0x62, 0xD8, 0x3D, 0xDE, 0x00]])).value == "\u{1F600}")
    }

    @Test
    func `the first of two equal keys in a binary dictionary stands`() throws {
        let bytes = Self.binary([[0xD2, 1, 1, 2, 3], [0x51, 0x6B], [0x51, 0x31], [0x51, 0x32]])
        #expect(try Plist.parse(bytes).value == .dictionary([("k", "1")]))
    }
}

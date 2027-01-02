import Plist
import Plist_Test_Support
import Testing

@Suite
struct `Plist.Serializable Tests` {
    enum Theme: String, Plist.Serializable {
        case dark
        case light
    }

    static func roundTrip<Value: Plist.Serializable>(_ value: Value) throws(Plist.Error) -> Value {
        try Value(plistBytes: Value.serialize(value).serialize(format: .binary))
    }

    @Test
    func `scalar values survive binary bytes`() throws {
        #expect(try Self.roundTrip("Ada") == "Ada")
        #expect(try Self.roundTrip(Int(-7)) == -7)
        #expect(try Self.roundTrip(Int64.max) == .max)
        #expect(try Self.roundTrip(1.5) == 1.5)
        #expect(try Self.roundTrip(true) == true)
        #expect(try Self.roundTrip(Plist.string("kept")) == .string("kept"))
    }

    @Test
    func `every narrower integer survives at its limits`() throws {
        #expect(try Self.roundTrip(Int8.min) == .min)
        #expect(try Self.roundTrip(Int16.min) == .min)
        #expect(try Self.roundTrip(Int32.min) == .min)
        #expect(try Self.roundTrip(UInt8.max) == .max)
        #expect(try Self.roundTrip(UInt16.max) == .max)
        #expect(try Self.roundTrip(UInt32.max) == .max)
    }

    @Test
    func `an integer outside the narrower type is refused`() {
        #expect(throws: Plist.Error.typeMismatch(expected: "integer (within UInt8 range)", got: "256")) {
            try UInt8.deserialize(.integer(256))
        }
    }

    @Test
    func `a raw-valued type is its raw value`() throws {
        #expect(Theme.serialize(.dark) == .string("dark"))
        #expect(try Theme.deserialize(.string("light")) == .light)
        #expect(throws: Plist.Error.typeMismatch(expected: "Theme", got: "sepia")) {
            try Theme.deserialize(.string("sepia"))
        }
    }

    @Test
    func `collections of serializable values survive binary bytes`() throws {
        #expect(try Self.roundTrip(["Ada", "Bo"]) == ["Ada", "Bo"])
        #expect(try Self.roundTrip(["a": 1, "b": 2]) == ["a": 1, "b": 2])
    }

    @Test
    func `an absent optional is null`() throws {
        #expect(Int?.serialize(nil) == .null)
        #expect(Int?.serialize(3) == .integer(3))
        #expect(try Int?.deserialize(.null) == nil)
        #expect(try Int?.deserialize(.integer(3)) == 3)
    }

    @Test
    func `an integer reads as a double`() throws {
        #expect(try Double.deserialize(.integer(2)) == 2.0)
    }

    @Test
    func `a value of another kind is refused with both kinds named`() {
        #expect(throws: Plist.Error.typeMismatch(expected: "string", got: "integer")) { try String.deserialize(1) }
        #expect(throws: Plist.Error.typeMismatch(expected: "string", got: "array")) { try String.deserialize(.array([])) }
        #expect(throws: Plist.Error.typeMismatch(expected: "string", got: "dictionary")) { try String.deserialize(.dictionary([])) }
        #expect(throws: Plist.Error.typeMismatch(expected: "integer", got: "string")) { try Int.deserialize("1") }
        #expect(throws: Plist.Error.typeMismatch(expected: "integer", got: "real")) { try Int64.deserialize(1.5) }
        #expect(throws: Plist.Error.typeMismatch(expected: "real or integer", got: "bool")) { try Double.deserialize(true) }
        #expect(throws: Plist.Error.typeMismatch(expected: "bool", got: "null")) { try Bool.deserialize(.null) }
        #expect(throws: Plist.Error.typeMismatch(expected: "array", got: "data")) { try [Int].deserialize(.data([])) }
        #expect(throws: Plist.Error.typeMismatch(expected: "dictionary", got: "date")) {
            try [String: Int].deserialize(.date(secondsSinceReferenceDate: 0))
        }
    }

    @Test
    func `a date and nil literals survive their formats`() throws {
        let date = Plist.date(secondsSinceReferenceDate: 12.5)
        #expect(try Plist.parse(date.serialize(format: .binary)) == date)

        let nothing: Plist = nil
        let listed = Plist.Value.array([nil])
        #expect(nothing == .null)
        #expect(try Plist.parse(Plist(listed).serialize(format: .binary)) == Plist(listed))
    }

    @Test
    func `data survives XML`() throws {
        let data = Plist.data([0, 1, 254, 255])
        #expect(try Plist.parse(data.serialize(format: .xml)) == data)
    }

    @Test
    func `bytes in no known format are refused`() {
        #expect(throws: Plist.Error.unknownFormat) {
            try Plist.parse(Array("no thing".utf8))
        }
    }

    @Test
    func `a binary version other than 00 or 01 is refused`() {
        #expect(throws: Plist.Error.unsupportedVersion("02")) {
            try Plist.parse(Array("bplist02".utf8) + Array(repeating: 0, count: 32))
        }
    }

    @Test
    func `a value reads back from its own property list`() throws {
        #expect(try Plist.Laws.identity("Ada"))
        #expect(try Plist.Laws.identity(Int64.min))
        #expect(try Plist.Laws.identity(UInt32.max))
        #expect(try Plist.Laws.identity(Theme.light))
        #expect(try Plist.Laws.identity([Int]?.some([1, 2])))
        #expect(try Plist.Laws.identity(["a": 0.5]))
    }
}

#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Plist
    import Testing

    extension Allocations {
        static let xml = """
            <?xml version="1.0" encoding="UTF-8"?>
            <plist version="1.0"><dict><key>name</key><string>value</string><key>count</key><integer>1</integer></dict></plist>
            """
        static let document = Plist.dictionary([("name", .string("value")), ("count", .integer(1))])

        @Test
        func `Plist.array(_:) keeps the values of its elements`() {
            Self.record("Plist.array(_:)", expected: 1) { Benchmark.consume(Plist.array([.null, .bool(true)])) }
        }

        @Test
        func `Plist.dictionary(_:) keeps the values of its members`() {
            Self.record("Plist.dictionary(_:)", expected: 1) { Benchmark.consume(Plist.dictionary([("a", .null)])) }
        }

        @Test
        func `Array.serialize(_:) keeps the values of its elements`() {
            Self.record("Array.serialize(_:)", expected: 1) { Benchmark.consume(Array<Plist>.serialize([.null, .bool(true)])) }
        }

        @Test
        func `Dictionary.serialize(_:) keeps the values of its members`() {
            Self.record("Dictionary.serialize(_:)", expected: 1) { Benchmark.consume(Dictionary<String, Plist>.serialize(["a": .null])) }
        }

        @Test
        func `Plist.Binary.serialize(_:) writes its objects and their offsets`() {
            Self.record("Plist.Binary.serialize(_:)", expected: 1) { Benchmark.consume(Plist.Binary.serialize(Self.document)) }
        }

        @Test
        func `Plist.XML.parse(_:) reads the document into values`() {
            Self.record("Plist.XML.parse(_:)", expected: 1) { Benchmark.consume(try? Plist.XML.parse(Self.xml)) }
        }

        @Test
        func `Plist.parse(xml:) reads the document into values`() {
            Self.record("Plist.parse(xml:)", expected: 1) { Benchmark.consume(try? Plist.parse(xml: Self.xml)) }
        }
    }
#endif

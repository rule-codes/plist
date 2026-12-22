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
            // CEILING: the plist keeps an array of the elements' values.
            Self.record("Plist.array(_:)", expected: 1) { Benchmark.consume(Plist.array([.null, true])) }
        }

        @Test
        func `Plist.dictionary(_:) keeps the values of its members`() {
            // CEILING: the plist keeps an array of the members' values.
            Self.record("Plist.dictionary(_:)", expected: 1) { Benchmark.consume(Plist.dictionary([("a", .null)])) }
        }

        @Test
        func `Array.serialize(_:) keeps the values of its elements`() {
            // CEILING: the plist keeps an array of the elements' values.
            Self.record("Array.serialize(_:)", expected: 1) { Benchmark.consume([Plist].serialize([.null, true])) }
        }

        @Test
        func `Dictionary.serialize(_:) keeps the values of its members`() {
            // CEILING: the plist keeps an array of the members' values; the dictionary's iteration makes one more.
            Self.record("Dictionary.serialize(_:)", expected: 2) { Benchmark.consume([String: Plist].serialize(["a": .null])) }
        }

        @Test
        func `Plist.Binary.serialize(_:) writes its objects and their offsets`() {
            // CEILING: the writer is an object; it keeps the objects, their offsets and the bytes it returns.
            Self.record("Plist.Binary.serialize(_:)", expected: 14) { Benchmark.consume(Plist.Binary.serialize(Self.document)) }
        }

        @Test
        func `Plist.XML.parse(_:) reads the document into values`() {
            // CEILING: the XML package's parser makes these allocations to read a document of two members.
            Self.record("Plist.XML.parse(_: String)", expected: 2325) {
                do { Benchmark.consume(try Plist.XML.parse(Self.xml)) } catch {}
            }
        }

        @Test
        func `Plist.parse(xml:) reads the document into values`() {
            // CEILING: the XML package's parser makes these allocations to read a document of two members.
            Self.record("Plist.parse(xml:)", expected: 2325) {
                do { Benchmark.consume(try Plist.parse(xml: Self.xml)) } catch {}
            }
        }

        @Test
        func `Plist.init(dictionaryLiteral:) keeps the values of its members`() {
            // CEILING: the plist keeps an array of the members' values.
            Self.record("Plist.init(dictionaryLiteral:)", expected: 1) {
                Benchmark.consume(Plist(dictionaryLiteral: ("a", .null)))
            }
        }

        @Test
        func `Plist.Value.init(dictionaryLiteral:) keeps the values of its members`() {
            // CEILING: the value keeps an array of the members' values.
            Self.record("Plist.Value.init(dictionaryLiteral:)", expected: 1) {
                Benchmark.consume(Plist.Value(dictionaryLiteral: ("a", .null)))
            }
        }
    }
#endif

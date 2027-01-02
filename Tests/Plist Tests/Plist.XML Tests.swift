import Plist
import Standard_Library_Extensions
import Testing

enum `Plist.XML Tests` {}

extension `Plist.XML Tests` {
    @Suite
    struct Parser {
        @Test
        func `Parse string element`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <string>Hello, World!</string>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(String(plist) == "Hello, World!")
        }

        @Test
        func `Parse integer element`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <integer>42</integer>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(Int64(plist) == 42)
        }

        @Test
        func `Parse negative integer`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <integer>-100</integer>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(Int64(plist) == -100)
        }

        @Test
        func `Parse real element`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <real>3.14159</real>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(Double(plist) == 3.14159)
        }

        @Test
        func `Parse true element`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <true/>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(Bool(plist) == true)
        }

        @Test
        func `Parse false element`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <false/>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(Bool(plist) == false)
        }

        @Test
        func `Parse data element`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <data>SGVsbG8=</data>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(plist.data == [0x48, 0x65, 0x6C, 0x6C, 0x6F])
        }

        @Test
        func `Parse date element`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <date>2024-01-15T12:30:00Z</date>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(plist.isDate)

            #expect(plist.date != nil)
        }

        @Test
        func `Parse array element`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <array>
                        <string>one</string>
                        <integer>2</integer>
                        <true/>
                    </array>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(plist.isArray)
            #expect(plist.array?.count == 3)
            #expect(String(plist[0]) == "one")
            #expect(Int64(plist[1]) == 2)
            #expect(Bool(plist[2]) == true)
        }

        @Test
        func `Parse dictionary element`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <dict>
                        <key>name</key>
                        <string>John</string>
                        <key>age</key>
                        <integer>30</integer>
                    </dict>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(plist.isDictionary)
            #expect(String(plist["name"]) == "John")
            #expect(Int64(plist["age"]) == 30)
        }

        @Test
        func `Parse nested structures`() throws {
            let xml = """
                <?xml version="1.0"?>
                <plist version="1.0">
                    <dict>
                        <key>user</key>
                        <dict>
                            <key>name</key>
                            <string>Alice</string>
                            <key>tags</key>
                            <array>
                                <string>swift</string>
                                <string>plist</string>
                            </array>
                        </dict>
                    </dict>
                </plist>
                """

            let plist = try Plist.XML.parse(xml)
            #expect(String(plist.user.name) == "Alice")
            #expect(String(plist.user.tags[0]) == "swift")
            #expect(String(plist.user.tags[1]) == "plist")
        }

        @Test(arguments: ["<key></key>", "<key/>"])
        func `Parse empty dictionary key`(key: String) throws {
            let xml = "<plist version=\"1.0\"><dict>\(key)<string>value</string></dict></plist>"

            let plist = try Plist.XML.parse(xml)
            #expect(String(plist[""]) == "value")
        }
    }
}

extension `Plist.XML Tests` {
    @Suite
    struct Serializer {
        @Test
        func `Serialize string`() throws {
            let plist = Plist.string("Hello")
            let bytes = try Plist.XML.serialize(plist)
            let xml = String(decoding: bytes, as: UTF8.self)

            #expect(xml.contains("<string>Hello</string>"))
        }

        @Test
        func `Serialize emits version attribute and DOCTYPE`() throws {
            let plist = Plist.string("hello")
            let xml = String(decoding: try Plist.XML.serialize(plist), as: UTF8.self)

            #expect(xml.contains("<plist version=\"1.0\">"))
            #expect(
                xml.contains(
                    "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">"
                )
            )

            let doctypeRange = xml.range(of: "<!DOCTYPE")
            let plistRange = xml.range(of: "<plist ")
            #expect(doctypeRange != nil)
            #expect(plistRange != nil)
            if let doctypeRange, let plistRange {
                #expect(doctypeRange.lowerBound < plistRange.lowerBound)
            }
        }

        @Test
        func `Serialize integer`() throws {
            let plist = Plist.integer(42)
            let bytes = try Plist.XML.serialize(plist)
            let xml = String(decoding: bytes, as: UTF8.self)

            #expect(xml.contains("<integer>42</integer>"))
        }

        @Test
        func `Serialize boolean`() throws {
            let trueValue: Plist = true
            let falseValue: Plist = false

            let trueXml = String(decoding: try Plist.XML.serialize(trueValue), as: UTF8.self)
            let falseXml = String(decoding: try Plist.XML.serialize(falseValue), as: UTF8.self)

            #expect(trueXml.contains("<true/>") || trueXml.contains("<true></true>"))
            #expect(falseXml.contains("<false/>") || falseXml.contains("<false></false>"))
        }

        @Test
        func `Serialize dictionary`() throws {
            let plist: Plist = [
                "name": "Bob",
                "age": 25,
            ]

            let bytes = try Plist.XML.serialize(plist)
            let xml = String(decoding: bytes, as: UTF8.self)

            #expect(xml.contains("<dict>"))
            #expect(xml.contains("<key>name</key>"))
            #expect(xml.contains("<string>Bob</string>"))
        }

        @Test
        func `Serialize a whole real beyond Int range`() throws {
            let xml = String(decoding: try Plist.XML.serialize(Plist.real(1e300)), as: UTF8.self)
            let parsed = try Plist.XML.parse(xml)

            #expect(Double(parsed) == 1e300)
        }

        @Test
        func `Serialize a whole real within Int range keeps the decimal point`() throws {
            let xml = String(decoding: try Plist.XML.serialize(Plist.real(42)), as: UTF8.self)

            #expect(xml.contains("<real>42.0</real>"))
        }

        @Test
        func `Serialize null to XML throws`() {
            #expect(throws: Plist.Error.unrepresentableInXML("null")) {
                try Plist.XML.serialize(Plist.null)
            }
            #expect(throws: Plist.Error.self) {
                try Plist.XML.serialize(Plist.dictionary([("key", Plist.null)]))
            }
        }

        @Test
        func `Serialize a date beyond the calendar throws`() {
            #expect(throws: Plist.Error.self) {
                try Plist.XML.serialize(Plist.date(secondsSinceReferenceDate: 1e300))
            }
            #expect(throws: Plist.Error.self) {
                try Plist.XML.serialize(Plist.date(secondsSinceReferenceDate: .nan))
            }
        }

        @Test
        func `Serialize the reference date`() throws {
            let plist = Plist.date(secondsSinceReferenceDate: 0)
            let xml = String(decoding: try Plist.XML.serialize(plist), as: UTF8.self)

            #expect(xml.contains("<date>2001-01-01T00:00:00"))
        }

        @Test
        func `Round-trip an empty dictionary key`() throws {
            let original: Plist = ["": "value"]

            let parsed = try Plist.XML.parse(try Plist.XML.serialize(original))

            #expect(parsed == original)
        }

        @Test
        func `Round-trip parsing and serialization`() throws {
            let original: Plist = [
                "string": "hello",
                "number": 42,
                "real": 3.14,
                "bool": true,
                "array": [1, 2, 3],
            ]

            let bytes = try Plist.XML.serialize(original)
            let parsed = try Plist.XML.parse(bytes)

            #expect(String(parsed["string"]) == "hello")
            #expect(Int64(parsed["number"]) == 42)
            #expect(Bool(parsed["bool"]) == true)
        }
    }
}

extension `Plist.XML Tests` {
    @Suite
    struct Fault {
        @Test(arguments: [
            ("", Plist.Error.missingRequiredElement("plist content")),
            ("<true/><false/>", .unexpectedElement(expected: "one plist object", got: "false")),
            ("<date></date>", .invalidDateFormat("empty")),
            ("<date>today</date>", .invalidDateFormat("today")),
            ("<colour/>", .unexpectedElement(expected: "plist element", got: "colour")),
            ("<integer/>", .typeMismatch(expected: "integer", got: "empty")),
            ("<integer>x</integer>", .typeMismatch(expected: "integer", got: "x")),
            ("<real/>", .typeMismatch(expected: "real", got: "empty")),
            ("<real>x</real>", .typeMismatch(expected: "real", got: "x")),
            ("<dict><true/></dict>", .unexpectedElement(expected: "key", got: "true")),
            ("<dict><key>a</key></dict>", .missingRequiredElement("value for key 'a'")),
        ])
        func `a damaged element is refused with its cause`(body: String, error: Plist.Error) {
            #expect(throws: error) { try Plist.parse(xml: "<plist>\(body)</plist>") }
        }

        @Test
        func `text that is no XML is refused`() {
            #expect(throws: Plist.Error.self) { try Plist.XML.parse(Array("<plist".utf8)) }
            let latin = Array("<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?><a>".utf8) + [0xE9]
            #expect(throws: Plist.Error.self) { try Plist.XML.parse(latin) }
        }
    }

    @Suite
    struct Whole {
        @Test(arguments: [
            ("<string><![CDATA[<!DOCTYPE html>]]></string>", Plist.Value.string("<!DOCTYPE html>")),
            ("<!DOCTYPE plist><plist><string><![CDATA[a<!DOCTYPE html>b]]></string></plist>", "a<!DOCTYPE html>b"),
            ("<!-- <!DOCTYPE a> --><!DOCTYPE plist [<!ELEMENT a (b)>]><plist><true/></plist>", true),
            ("<?a <!DOCTYPE a> ?>\n<!---->\n<!DOCTYPE plist>\n<plist><!-- <!DOCTYPE a> --><true/></plist>", true),
        ])
        func `a document type is left out only before the root`(text: String, value: Plist.Value) throws {
            #expect(try Plist.XML.parse(text).value == value)
            #expect(try Plist.parse(Array(text.utf8)).value == value)
        }

        @Test(arguments: [
            "<plist><!DOCTYPE plist><true/></plist>", "<plist><string>a<!DOCTYPE plist></string></plist>",
            "<plist><true/></plist><!DOCTYPE plist>", "<!DOCTYPE plist", "<!-- <!DOCTYPE plist>",
        ])
        func `a document type elsewhere is refused`(text: String) {
            #expect(throws: Plist.Error.self) { try Plist.XML.parse(text) }
        }

        @Test(arguments: [
            "<!DOCTYPE plist>", "<!DOCTYPE plist [ <!ENTITY a \">\"> [ ] ]>", "<!DOCTYPE plist SYSTEM 'x' [<!ELEMENT a (b)>]>",
        ])
        func `a document type is left out`(doctype: String) throws {
            #expect(try Plist.parse(xml: "<?xml version=\"1.0\"?>\(doctype)<plist><true/></plist>") == true)
        }

        @Test
        func `comments and instructions are left out`() throws {
            #expect(try Plist.parse(xml: "<plist><!-- a --><?b c?><string>x<!-- d --><?e f?>y</string></plist>") == "xy")
        }

        @Test(arguments: [
            ("2001-01-01T00:00:00Z", 0.0), ("2001-01-02T03:04:05Z", 97_445), ("2001-01-01T01:00:00+01:00", 0),
            ("2000-12-31T23:59:59.5Z", -0.5), ("0001-01-01T00:00:00Z", -63_113_904_000), ("9999-12-31T23:59:59Z", 252_423_993_599),
        ])
        func `a date is read as seconds since 2001`(written: String, seconds: Double) throws {
            #expect(try Plist.parse(xml: "<date>\(written)</date>").date == seconds)
        }

        @Test(arguments: [
            "2001-02-02T00:09:59.51", "2001-01-01T00:00:00.1Z", "2001-01-12T13:46:40.123456789Z",
            "2000-12-31T23:59:59.999999999Z", "2000-12-01T00:00:00.000000003Z", "2001-03-15T00:00:00.700000001Z",
            "2001-06-02T00:09:59.999999999Z", "0001-06-02T00:09:59.5Z", "7825-01-02T01:04:05.25Z",
        ])
        func `a date that was read is written and reads back`(written: String) throws {
            let read = try Plist.parse(xml: "<date>\(written)</date>")
            #expect(try Plist.XML.parse(Plist.XML.serialize(read)) == read)
        }

        @Test(arguments: [
            "0000-01-01T00:00:00+00:01", "9999-12-31T23:59:59-00:01", "9999-12-31T23:59:59.999999999Z",
        ])
        func `a date that cannot be written is refused`(written: String) {
            #expect(throws: Plist.Error.invalidDateFormat(written)) { try Plist.parse(xml: "<date>\(written)</date>") }
        }

        @Test(arguments: ["0000-01-01T00:00:00Z", "9999-12-31T23:59:59Z"])
        func `the first and the last date are written and read back`(written: String) throws {
            let read = try Plist.parse(xml: "<date>\(written)</date>")
            #expect(try Plist.XML.parse(Plist.XML.serialize(read)) == read)
        }

        @Test
        func `a date is written to the second below it`() throws {
            #expect(try Plist.date(secondsSinceReferenceDate: 97_445).serialize.xml().contains("<date>2001-01-02T03:04:05Z</date>"))
            #expect(Plist.XML.format(date: -1e-20)?.hasPrefix("2000-12-31T23:59:59.999999999") == true)
            #expect(Plist.XML.format(date: 9_223_372_036_854_774_784) == nil)
            #expect(Plist.XML.format(date: .infinity) == nil)
            #expect(Plist.XML.format(date: 1e15) == nil)
        }

        @Test
        func `each kind of value is written as its element`() throws {
            let plist: Plist = ["a": [1, 2.5, true, "x"], "b": .data([1, 2]), "c": .dictionary([])]
            #expect(
                try plist.serialize.xml().hasSuffix(
                    "<plist version=\"1.0\"><dict><key>a</key><array><integer>1</integer><real>2.5</real><true/><string>x</string></array>"
                        + "<key>b</key><data>AQI=</data><key>c</key><dict/></dict></plist>"
                )
            )
        }

        @Test
        func `a character that XML does not hold is refused, in a string and in a key`() {
            #expect(throws: Plist.Error.self) {
                try Plist.XML.serialize(Plist(.string("\u{1}")))
            }
            #expect(throws: Plist.Error.self) {
                try Plist.XML.serialize(Plist.dictionary([("\u{1}", Plist(.string("value")))]))
            }
        }

        @Test
        func `an integer beyond 64 bits is refused`() {
            #expect(throws: Plist.Error.unrepresentableInXML("integer 18446744073709551616")) {
                try Plist.XML.serialize(Plist(.integer(18_446_744_073_709_551_616)))
            }
        }
    }
}

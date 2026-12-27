import Plist
import Testing
import XML

enum `Plist.Value Tests` {}

extension `Plist.Value Tests` {
    @Suite
    struct Test {
        @Test
        func `String creation and access`() {
            let plist = Plist.string("hello")
            #expect(plist.isString)
            #expect(String(plist) == "hello")
            #expect(!plist.isInteger)
            #expect(Int64(plist) == nil)
        }

        @Test
        func `Integer creation and access`() {
            let plist = Plist.integer(42)
            #expect(plist.isInteger)
            #expect(Int64(plist) == 42)
            #expect(Int(plist) == 42)
            #expect(!plist.isString)
        }

        @Test
        func `Real creation and access`() {
            let plist = Plist.real(3.14)
            #expect(plist.isReal)
            #expect(Double(plist) == 3.14)
        }

        @Test
        func `Bool creation and access`() {
            let trueValue: Plist = true
            let falseValue: Plist = false

            #expect(trueValue.isBool)
            #expect(Bool(trueValue) == true)
            #expect(Bool(falseValue) == false)
        }

        @Test
        func `Data creation and access`() {
            let bytes: [UInt8] = [0x48, 0x65, 0x6C, 0x6C, 0x6F]
            let plist = Plist.data(bytes)

            #expect(plist.isData)
            #expect(plist.data == bytes)
        }

        @Test
        func `Array creation and access`() {
            let plist = Plist.array([
                .string("one"),
                .integer(2),
                true,
            ])

            #expect(plist.isArray)
            #expect(plist.array?.count == 3)
            #expect(String(plist[0]) == "one")
            #expect(Int(plist[1]) == 2)
            #expect(Bool(plist[2]) == true)
        }

        @Test
        func `Dictionary creation and access`() {
            let plist = Plist.dictionary([
                ("name", .string("John")),
                ("age", .integer(30)),
            ])

            #expect(plist.isDictionary)
            #expect(String(plist["name"]) == "John")
            #expect(Int(plist["age"]) == 30)
            #expect(String(plist.name) == "John")
            #expect(Int(plist.age) == 30)
        }

        @Test
        func `Null access for missing keys`() {
            let plist = Plist.dictionary([("key", .string("value"))])

            #expect(plist["missing"].isNull)
            #expect(plist.missing.isNull)
            #expect(String(plist.missing) == nil)
        }

        @Test
        func `Subscript out of bounds returns null`() {
            let plist = Plist.array([.integer(1)])

            #expect(plist[5].isNull)
        }
    }
}

enum `Plist Tests` {}

extension `Plist Tests` {
    @Suite
    struct Test {
        @Test
        func `Boolean literal`() {
            let plist: Plist = true
            #expect(Bool(plist) == true)
        }

        @Test
        func `Integer literal`() {
            let plist: Plist = 42
            #expect(Int64(plist) == 42)
        }

        @Test
        func `Float literal`() {
            let plist: Plist = 3.14
            #expect(Double(plist) == 3.14)
        }

        @Test
        func `String literal`() {
            let plist: Plist = "hello"
            #expect(String(plist) == "hello")
        }

        @Test
        func `Array literal`() {
            let plist: Plist = [1, 2, 3]
            #expect(plist.array?.count == 3)
            #expect(Int64(plist[0]) == 1)
        }

        @Test
        func `Dictionary literal`() {
            let plist: Plist = [
                "name": "Alice",
                "age": 25,
            ]
            #expect(String(plist.name) == "Alice")
            #expect(Int64(plist.age) == 25)
        }

        @Test
        func `Nested literal`() {
            let plist: Plist = [
                "user": [
                    "name": "Bob",
                    "tags": ["swift", "plist"],
                ]
            ]
            #expect(String(plist.user.name) == "Bob")
            #expect(String(plist.user.tags[0]) == "swift")
        }

        @Test
        func `Dictionary conversion keeps the last duplicate key`() {
            let plist = Plist.dictionary([("key", .integer(1)), ("key", .integer(2))])
            #expect(Int64(plist.key) == 1)
            #expect([String: Plist](plist)?["key"] == .integer(2))
            #expect([String: Plist](Plist.integer(1)) == nil)
        }

        @Test
        func `Serialize writes either format`() throws {
            let plist: Plist = ["name": "Alice", "age": 25]
            #expect(try Plist.parse(plist.serialize(format: .binary)) == plist)
            #expect(try Plist.parse(plist.serialize()) == plist)
        }

        @Test
        func `Serialize XML text in either layout`() throws {
            let plist: Plist = ["name": "Alice"]
            let compacted = try plist.serialize.xml()
            let indented = try plist.serialize.xml(layout: .indented)
            #expect(compacted.contains("<dict><key>name</key><string>Alice</string></dict>"))
            #expect(indented != compacted)
            #expect(try Plist.parse(xml: indented) == plist)
        }
    }
}

enum `Plist.Format Tests` {}

extension `Plist.Format Tests` {
    @Suite
    struct Test {
        @Test
        func `Detect XML format with declaration`() {
            let xml = "<?xml version=\"1.0\"?><plist></plist>"
            let format = Plist.Format.detect(Array(xml.utf8))
            #expect(format == .xml)
        }

        @Test
        func `Detect XML format with plist tag`() {
            let xml = "<plist version=\"1.0\"><dict></dict></plist>"
            let format = Plist.Format.detect(Array(xml.utf8))
            #expect(format == .xml)
        }

        @Test
        func `Detect binary format`() {
            let binary: [UInt8] = [0x62, 0x70, 0x6C, 0x69, 0x73, 0x74, 0x30, 0x30]
            let format = Plist.Format.detect(binary)
            #expect(format == .binary)
        }

        @Test
        func `Unknown format`() {
            let unknown: [UInt8] = [0x00, 0x01, 0x02, 0x03, 0x04, 0x05]
            let format = Plist.Format.detect(unknown)
            #expect(format == nil)
        }
    }
}

extension `Plist Tests` {
    @Suite
    struct Conversion {
        @Test
        func `a value of another kind or range converts to nothing`() {
            #expect(Bool(Plist("a")) == nil)
            #expect(Int(Plist("a")) == nil)
            #expect(Int64(Plist("a")) == nil)
            #expect(Double(Plist("a")) == nil)
            #expect(Double(Plist(3)) == 3)
            let wide = Plist(.integer(9_223_372_036_854_775_808))
            #expect(Int(wide) == nil)
            #expect(Int64(wide) == nil)
            #expect(throws: Plist.Error.typeMismatch(expected: "integer (within Int range)", got: "integer (overflow)")) {
                try Int.deserialize(wide)
            }
            #expect(throws: Plist.Error.typeMismatch(expected: "integer (within Int64 range)", got: "9223372036854775808")) {
                try Int64.deserialize(wide)
            }
        }

        @Test
        func `a list has a value at each place and none past its end`() {
            let list: Plist = [1, 2]
            #expect(list[1] == 2)
            #expect(list[2].isNull)
            #expect(list["a"].isNull)
            #expect(Plist("a")[0].isNull)
            #expect(Plist(["a": 1])["b"].isNull)
        }

        @Test
        func `a value is of its own kind and no other`() {
            let kinds: [(Plist, KeyPath<Plist, Bool>)] = [
                ("a", \.isString), (1, \.isInteger), (1.5, \.isReal), (true, \.isBool), (.data([]), \.isData),
                (.date(secondsSinceReferenceDate: 0), \.isDate), (.array([]), \.isArray), (.dictionary([]), \.isDictionary),
                (nil, \.isNull),
            ]
            for (index, kind) in kinds.enumerated() {
                #expect(kinds.map { kind.0[keyPath: $0.1] } == kinds.indices.map { $0 == index })
            }
        }

        @Test
        func `dictionaries differ in length, key or value`() {
            let one = Plist.Value.dictionary([("a", 1)])
            #expect(one == .dictionary([("a", 1)]))
            #expect(one != .dictionary([("a", 2)]))
            #expect(one != .dictionary([("b", 1)]))
            #expect(one != .dictionary([("a", 1), ("b", 1)]))
        }

        @Test(arguments: [
            (Plist.Error.invalidXML(message: "m", line: 1, column: 2), "Invalid XML at line 1, column 2: m"),
            (.missingRequiredElement("e"), "Missing required element: e"),
            (.invalidDateFormat("d"), "Invalid date format: d"),
            (.invalidObjectReference(3), "Invalid object reference: 3"),
            (.missingKey("k"), "Missing required key: k"),
        ])
        func `an error describes what it holds`(error: Plist.Error, description: String) {
            #expect(error.description == description)
        }
    }
}

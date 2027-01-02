internal import Byte
internal import IETF_RFC_4648
internal import ISO_8601_1
public import XML

extension Plist {

    public enum XML {}
}

extension Plist.XML {

    public static func parse(_ string: String) throws(Plist.Error) -> Plist {
        let document: W3C.XML.Document
        do throws(W3C.XML.Parse.Error) {
            document = try W3C.XML.Document(removingDoctype([UInt8](string.utf8)), depth: 513, encoding: .utf8)
        } catch {
            throw .invalidXML(message: "\(error)", line: 0, column: 0)
        }

        return try parseDocument(document)
    }

    private static func removingDoctype(_ text: [UInt8]) -> [UInt8] {
        let declaration = afterPrologue(of: text)
        guard declaration.starts(with: "<!DOCTYPE".utf8) else { return text }

        var depth = 0
        let rest = declaration.drop { unit in
            if unit == UInt8(ascii: "[") {
                depth &+= 1
            } else if unit == UInt8(ascii: "]") {
                depth &-= 1
            }
            return unit != UInt8(ascii: ">") || depth > 0
        }
        return text.dropLast(declaration.count) + rest.dropFirst()
    }

    private static func afterPrologue(of text: [UInt8]) -> ArraySlice<UInt8> {
        var rest = text.drop(while: isSpace)
        while true {
            let terminator: String
            if rest.starts(with: "<?".utf8) {
                terminator = "?>"
            } else if rest.starts(with: "<!--".utf8) {
                terminator = "-->"
                rest = rest.dropFirst(4)
            } else {
                return rest
            }
            while !rest.isEmpty, !rest.starts(with: terminator.utf8) {
                rest = rest.dropFirst().drop { $0 != terminator.utf8.first }
            }
            rest = rest.dropFirst(terminator.utf8.count).drop(while: isSpace)
        }
    }

    public static func parse<Bytes>(
        _ bytes: Bytes
    ) throws(Plist.Error) -> Plist
    where Bytes: Swift.Collection<UInt8>, Bytes: Sendable {
        if let text = Plist.Encoding(of: bytes).text(of: bytes) {
            return try parse(text)
        }

        let document: W3C.XML.Document
        do throws(W3C.XML.Parse.Error) {
            document = try W3C.XML.Document(bytes, depth: 513)
        } catch {
            throw .invalidXML(message: "\(error)", line: 0, column: 0)
        }
        return try parseDocument(document)
    }
}

extension Plist.XML {
    private static func parseDocument(_ document: W3C.XML.Document) throws(Plist.Error) -> Plist {
        let root = document.root

        guard root.name.qualified == "plist" else {
            return Plist(try parseElement(root))
        }

        let children = try elements(of: root)
        guard let content = children.first else {
            throw .missingRequiredElement("plist content")
        }
        if let second = children.dropFirst().first {
            throw .unexpectedElement(expected: "one plist object", got: second.name.qualified)
        }

        return Plist(try parseElement(content))
    }

    private static func elements(of element: W3C.XML.Element) throws(Plist.Error) -> [W3C.XML.Element] {
        var elements: [W3C.XML.Element] = []
        for content in element.content {
            switch content {
            case .element(let child):
                elements.append(child)

            case .text(let text) where text.utf8.allSatisfy(isSpace):
                continue

            case .text, .cdata:
                throw .unexpectedElement(expected: "element", got: "text")

            case .comment, .instruction:
                continue
            }
        }
        return elements
    }

    private static func text(of element: W3C.XML.Element) throws(Plist.Error) -> String {
        var result = ""
        for content in element.content {
            switch content {
            case .text(let text), .cdata(let text):
                result += text

            case .element(let child):
                throw .unexpectedElement(expected: "text", got: child.name.qualified)

            case .comment, .instruction:
                continue
            }
        }
        return result
    }

    private static func isSpace(_ byte: UInt8) -> Bool {
        byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D
    }
}

extension Plist.XML {
    private static func parseElement(_ root: W3C.XML.Element) throws(Plist.Error) -> Plist.Value {
        var open: [Plist.XML.Container] = []
        var element = root
        while true {
            var parsed: Plist.Value?
            switch element.name.qualified {
            case "array":
                open.append(Plist.XML.Container(array: try elements(of: element)))

            case "dict":
                open.append(Plist.XML.Container(dictionary: try elements(of: element)))

            default:
                parsed = try parseScalar(element)
            }

            while true {
                if let value = parsed {
                    guard !open.isEmpty else { return value }
                    open[open.endIndex - 1].take(value)
                }
                if let child = try child(of: &open[open.endIndex - 1]) {
                    element = child
                    break
                }
                parsed = open.removeLast().value
            }
        }
    }

    private static func child(of container: inout Plist.XML.Container) throws(Plist.Error) -> W3C.XML.Element? {
        guard let first = container.children.popFirst() else { return nil }
        guard container.isDictionary else { return first }

        guard first.name.qualified == "key" else {
            throw .unexpectedElement(expected: "key", got: first.name.qualified)
        }
        container.key = try text(of: first)
        guard let value = container.children.popFirst() else {
            throw .missingRequiredElement("value for key '\(container.key)'")
        }
        return value
    }

    private static func parseScalar(_ element: W3C.XML.Element) throws(Plist.Error) -> Plist.Value {
        let name = element.name.qualified

        switch name {
        case "string":
            return .string(try text(of: element))

        case "integer":
            return .integer(try parseInteger(try text(of: element)))

        case "real":
            return .real(try parseReal(try text(of: element)))

        case "true", "false":
            guard try text(of: element).isEmpty else {
                throw .typeMismatch(expected: "empty \(name)", got: "text")
            }
            return .bool(name == "true")

        case "data":
            guard let bytes = IETF.RFC.`4648`.Base64.decode(try text(of: element), strictness: .lenient) else {
                throw .invalidBase64Data
            }
            return .data(bytes.map({ $0.underlying }))

        case "date":
            let written = try text(of: element)
            guard !written.isEmpty else {
                throw .invalidDateFormat("empty")
            }
            return .date(try parseDate(written))

        default:
            throw .unexpectedElement(expected: "plist element", got: name)
        }
    }

    private static func parseInteger(_ written: String) throws(Plist.Error) -> Int128 {
        let fault = Plist.Error.typeMismatch(expected: "integer", got: written.isEmpty ? "empty" : written)
        var rest = written.utf8.drop(while: isSpace)
        let minus = UInt8(ascii: "-")
        let plus = UInt8(ascii: "+")
        let isNegative = rest.first == minus
        if isNegative || rest.first == plus {
            rest = rest.dropFirst().drop(while: isSpace)
        }
        var radix = 10
        if rest.starts(with: "0x".utf8) || rest.starts(with: "0X".utf8) {
            radix = 16
            rest = rest.dropFirst(2)
        }
        guard rest.first != plus, rest.first != minus,
            let magnitude = UInt64(String(Substring(rest)), radix: radix)
        else { throw fault }
        let value = isNegative ? -Int128(magnitude) : Int128(magnitude)
        guard value >= Int128(Int64.min) else { throw fault }
        return value
    }

    private static func parseReal(_ written: String) throws(Plist.Error) -> Double {
        let fault = Plist.Error.typeMismatch(expected: "real", got: written.isEmpty ? "empty" : written)
        let rest = String(Substring(written.utf8.drop(while: isSpace)))
        let lowercased = rest.lowercased()
        let isSigned = lowercased.hasPrefix("+") || lowercased.hasPrefix("-")
        guard lowercased.allSatisfy({ "0123456789+-.einfaty".contains($0) }),
            !(isSigned && lowercased.dropFirst() == "nan"),
            let value = Double(rest)
        else { throw fault }
        return value
    }
}

extension Plist.XML {

    public static let appleReferenceEpochOffset: Int = 978_307_200

    private static func parseDate(_ text: String) throws(Plist.Error) -> Double {

        let dateTime: ISO.`8601`.`1`.DateTime
        do throws(ISO.`8601`.`1`.DateTime.Parser.Error) {
            dateTime = try ISO.`8601`.`1`.DateTime(text)
        } catch {
            throw .invalidDateFormat(text)
        }

        let unixSeconds =
            dateTime.date.daysSinceUnixEpoch &* 86_400
            &+ dateTime.hour &* 3_600 &+ dateTime.minute &* 60 &+ dateTime.second
            &- dateTime.offset.seconds
        let nanoseconds = dateTime.nanoseconds
        let seconds =
            Double(unixSeconds &- appleReferenceEpochOffset)
            + Double(nanoseconds) / 1_000_000_000
        guard writable.contains(seconds) else {
            throw .invalidDateFormat(text)
        }
        return seconds
    }

    private static let writable: Range<Double> = -63_145_526_400..<252_423_993_600
}

extension Plist.XML {

    private static let xmlDeclaration = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>"

    private static let doctype =
        "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">"
}

extension Plist.XML {

    public static func serialize(
        _ plist: Plist,
        layout: XML.Serialize.Layout = .compacted
    ) throws(Plist.Error) -> [UInt8] {
        let rootElement = try serializeValue(plist.value)
        let plistElement = XML.element(
            "plist",
            attributes: [XML.Attribute(name: "version", value: "1.0")],
            children: [rootElement]
        )

        var bytes = Array((xmlDeclaration + "\n" + doctype + "\n").utf8)
        do throws(XML.Error) {
            bytes.append(contentsOf: try plistElement.serialize.bytes(layout))
        } catch {
            throw .unrepresentableInXML("\(error)")
        }
        return bytes
    }
}

extension Plist.XML {
    private static func serializeValue(_ root: Plist.Value) throws(Plist.Error) -> XML {
        var open: [Plist.XML.Branch] = []
        var value = root
        while true {
            var serialized: XML?
            switch value {
            case .array(let elements):
                open.append(Plist.XML.Branch(array: elements))

            case .dictionary(let members):
                open.append(Plist.XML.Branch(dictionary: members))

            default:
                serialized = try serializeScalar(value)
            }

            while true {
                if let element = serialized {
                    guard !open.isEmpty else { return element }
                    open[open.endIndex - 1].children.append(element)
                }
                if let next = open[open.endIndex - 1].next() {
                    value = next
                    break
                }
                serialized = open.removeLast().element
            }
        }
    }

    private static func serializeScalar(_ value: Plist.Value) throws(Plist.Error) -> XML {
        switch value {
        case .string(let text):
            return XML.element("string", text: text)

        case .integer(let number):
            guard Int64(exactly: number) != nil || UInt64(exactly: number) != nil else {
                throw .unrepresentableInXML("integer \(number)")
            }
            return XML.element("integer", text: String(number))

        case .real(let number):

            let text =
                if number.isNaN {
                    "nan"
                } else if !number.isZero, let whole = Int(exactly: number) {
                    "\(whole).0"
                } else {
                    String(number)
                }
            return XML.element("real", text: text)

        case .bool(let flag):
            return flag ? XML.element("true") : XML.element("false")

        case .data(let bytes):
            let base64 = IETF.RFC.`4648`.Base64.encode(bytes.lazy.map(Byte.init(bitPattern:)), padding: .included)
            let base64String = String(decoding: base64.lazy.map({ $0.underlying }), as: UTF8.self)
            return XML.element("data", text: base64String)

        case .date(let secondsSinceRef):
            guard let text = format(date: secondsSinceRef) else {
                throw .unrepresentableInXML("date \(secondsSinceRef) seconds since 2001-01-01")
            }
            return XML.element("date", text: text)

        case .array, .dictionary, .null:
            throw .unrepresentableInXML("null")
        }
    }
}

extension Plist.XML {
    public static func format(date secondsSinceRef: Double) -> String? {

        let wholeSeconds = secondsSinceRef.rounded(.down)
        guard let whole = Int(exactly: wholeSeconds),
            let fraction = Int(exactly: ((secondsSinceRef - wholeSeconds) * 1_000_000_000).rounded())
        else { return nil }
        let shifted = whole.addingReportingOverflow(appleReferenceEpochOffset)
        guard !shifted.overflow else { return nil }

        do throws(ISO.`8601`.`1`.DateTime.Error) {
            return ISO.`8601`.`1`.DateTime.Formatter.format(
                try dateTime(unixSeconds: shifted.partialValue, nanoseconds: min(fraction, 999_999_999))
            )
        } catch {
            return nil
        }
    }

    private static func dateTime(
        unixSeconds: Int,
        nanoseconds: Int
    ) throws(ISO.`8601`.`1`.DateTime.Error) -> ISO.`8601`.`1`.DateTime {
        let secondOfDay = (unixSeconds % 86_400 + 86_400) % 86_400

        let date: ISO.`8601`.`1`.CalendarDate
        do throws(ISO.`8601`.`1`.CalendarDate.Error) {
            date = try ISO.`8601`.`1`.CalendarDate(daysSinceUnixEpoch: (unixSeconds &- secondOfDay) / 86_400)
        } catch {
            throw .date(error)
        }

        return try ISO.`8601`.`1`.DateTime(
            date: date,
            hour: secondOfDay / 3_600,
            minute: secondOfDay % 3_600 / 60,
            second: secondOfDay % 60,
            nanoseconds: nanoseconds
        )
    }
}

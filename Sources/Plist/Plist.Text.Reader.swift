extension Plist.Text {

    struct Reader {
        private var rest: ArraySlice<UInt16>
        private var depth = 0

        init(_ text: Swift.String) {
            rest = Swift.ArraySlice(text.utf16)
        }
    }
}

extension Plist.Text.Reader {
    mutating func document() throws(Plist.Error) -> Plist.Value {
        skip()
        guard let start = peek() else { return .dictionary([]) }
        let first = rest
        let value = try value()
        skip()
        guard peek() != nil else { return value }
        guard case .string = value, !["{", "(", "<"].contains(start) else {
            throw .unknownFormat
        }
        rest = first
        return try entries()
    }
}

extension Plist.Text.Reader {
    private func peek() -> Unicode.Scalar? {
        rest.first.flatMap(Unicode.Scalar.init)
    }

    private mutating func take(_ scalar: Unicode.Scalar) -> Bool {
        guard peek() == scalar else { return false }
        rest = rest.dropFirst()
        return true
    }

    private func isSpace(_ unit: UInt16) -> Bool {
        switch unit {
        case 0x09...0x0D, 0x20, 0x2028, 0x2029: true
        default: false
        }
    }

    private func isBreak(_ unit: UInt16) -> Bool {
        switch unit {
        case 0x0A, 0x0D, 0x2028, 0x2029: true
        default: false
        }
    }

    private mutating func skip() {
        while true {
            skipSpace()
            guard rest.first == 0x2F, let mark = rest.dropFirst().first, mark == 0x2F || mark == 0x2A else { return }
            rest = rest.dropFirst(2)
            if mark == 0x2F {
                rest = rest.drop { !isBreak($0) }
            } else {
                while !rest.isEmpty, !rest.starts(with: [0x2A, 0x2F]) {
                    rest = rest.dropFirst().drop { $0 != 0x2A }
                }
                rest = rest.dropFirst(2)
            }
        }
    }

    private mutating func skipSpace() {
        if let unit = rest.first, isSpace(unit) {
            rest = rest.drop(while: isSpace)
        }
    }
}

extension Plist.Text.Reader {
    private mutating func value() throws(Plist.Error) -> Plist.Value {
        guard depth < Plist.depth else { throw .unknownFormat }
        depth += 1
        defer { depth -= 1 }
        if take("{") {
            let dictionary = try entries()
            guard take("}") else { throw .unknownFormat }
            return dictionary
        }
        if take("(") { return try elements() }
        if take("<") { return try data() }
        return .string(try string())
    }

    private mutating func elements() throws(Plist.Error) -> Plist.Value {
        var elements: [Plist.Value] = []
        while true {
            skip()
            if take(")") { return .array(elements) }
            elements.append(try value())
            skip()
            if take(",") { continue }
            guard take(")") else { throw .unknownFormat }
            return .array(elements)
        }
    }

    private mutating func entries() throws(Plist.Error) -> Plist.Value {
        var members = Plist.Members()
        while true {
            skip()
            guard let unit = rest.first, unit == 0x22 || unit == 0x27 || isBare(unit) else {
                return .dictionary(members.list)
            }
            let key: Swift.String
            do throws(Plist.Error) {
                key = try string()
            } catch {
                return .dictionary(members.list)
            }
            skip()
            if take(";") {
                members.set(key, .string(key))
                continue
            }
            guard take("=") else { throw .unknownFormat }
            skip()
            members.set(key, try value())
            skip()
            guard take(";") else { throw .unknownFormat }
        }
    }
}

extension Plist.Text.Reader {
    private mutating func digit(radix: UInt16) -> UInt16? {
        guard let digit = rest.first.flatMap(hexadecimal), digit < radix else { return nil }
        rest = rest.dropFirst()
        return digit
    }

    private func hexadecimal(_ unit: UInt16) -> UInt16? {
        switch unit {
        case 0x30...0x39: unit &- 0x30
        case 0x41...0x46: unit &- 0x37
        case 0x61...0x66: unit &- 0x57
        default: nil
        }
    }

    private mutating func data() throws(Plist.Error) -> Plist.Value {
        var bytes: [UInt8] = []
        while true {
            skipSpace()
            if take(">") { return .data(bytes) }
            guard let high = digit(radix: 16), let low = digit(radix: 16) else {
                throw .unknownFormat
            }
            bytes.append(UInt8(truncatingIfNeeded: high << 4 | low))
        }
    }

    private func isBare(_ unit: UInt16) -> Bool {
        switch unit {
        case 0x61...0x7A, 0x41...0x5A, 0x2D...0x3A, 0x5F, 0x24: true
        default: false
        }
    }

    private mutating func string() throws(Plist.Error) -> Swift.String {
        if let quote = peek(), quote == "\"" || quote == "'" {
            rest = rest.dropFirst()
            return try quoted(by: quote)
        }
        let bare = rest.prefix(while: isBare)
        guard !bare.isEmpty else { throw .unknownFormat }
        rest = rest.dropFirst(bare.count)
        return Swift.String(decoding: bare, as: UTF16.self)
    }

    private mutating func quoted(by quote: Unicode.Scalar) throws(Plist.Error) -> Swift.String {
        var text: [UInt16] = []
        while true {
            let plain = rest.prefix { UInt32($0) != quote.value && $0 != 0x5C }
            rest = rest.dropFirst(plain.count)
            if take(quote) {
                return text.isEmpty
                    ? Swift.String(decoding: plain, as: UTF16.self) : Swift.String(decoding: text + plain, as: UTF16.self)
            }
            guard take("\\") else { throw .unknownFormat }
            text += plain
            text.append(try escaped())
        }
    }

    private mutating func escaped() throws(Plist.Error) -> UInt16 {
        if let first = digit(radix: 8) {
            return Plist.Text.Octal.unit(UInt8(truncatingIfNeeded: number(first, radix: 8, digits: 2)))
        }
        guard let unit = rest.popFirst() else { throw .unknownFormat }
        switch Unicode.Scalar(unit) {
        case "U": return number(0, radix: 16, digits: 4)
        case "a": return 0x07
        case "b": return 0x08
        case "f": return 0x0C
        case "n": return 0x0A
        case "r": return 0x0D
        case "t": return 0x09
        case "v": return 0x0B

        default:
            return unit
        }
    }

    private mutating func number(_ first: UInt16, radix: UInt16, digits: Int) -> UInt16 {
        var number = first
        for _ in 0..<digits {
            guard let digit = digit(radix: radix) else { break }
            number = number &* radix | digit
        }
        return number
    }
}

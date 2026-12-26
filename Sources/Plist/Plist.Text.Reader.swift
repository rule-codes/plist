extension Plist.Text {

    struct Reader {
        private let units: [UInt16]
        private var position = 0
        private var depth = 0

        init(_ text: Swift.String) {
            units = Swift.Array(text.utf16)
        }
    }
}

extension Plist.Text.Reader {
    mutating func document() throws(Plist.Error) -> Plist.Value {
        skip()
        guard let start = peek() else { return .dictionary([]) }
        let first = position
        let value = try value()
        skip()
        guard peek() != nil else { return value }
        guard case .string = value, !["{", "(", "<"].contains(start) else {
            throw .unknownFormat
        }
        position = first
        return try entries()
    }
}

extension Plist.Text.Reader {
    private func peek(_ offset: Int = 0) -> Unicode.Scalar? {
        position + offset < units.count ? Unicode.Scalar(units[position + offset]) : nil
    }

    private mutating func take(_ scalar: Unicode.Scalar) -> Bool {
        guard peek() == scalar else { return false }
        position += 1
        return true
    }

    private func isSpace(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x09...0x0D, 0x20, 0x2028, 0x2029: true
        default: false
        }
    }

    private func isBreak(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x0A, 0x0D, 0x2028, 0x2029: true
        default: false
        }
    }

    private mutating func skip() {
        while position < units.count {
            if let scalar = peek(), isSpace(scalar) {
                position += 1
            } else if peek() == "/", peek(1) == "/" {
                while position < units.count, peek().map(isBreak) != true {
                    position += 1
                }
            } else if peek() == "/", peek(1) == "*" {
                position += 2
                while position < units.count, !(peek() == "*" && peek(1) == "/") {
                    position += 1
                }
                position = Swift.min(position + 2, units.count)
            } else {
                return
            }
        }
    }
}

extension Plist.Text.Reader {
    private mutating func value() throws(Plist.Error) -> Plist.Value {
        guard depth < 512 else { throw .unknownFormat }
        depth += 1
        defer { depth -= 1 }
        if take("{") {
            let dictionary = try entries()
            skip()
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
            guard let scalar = peek(), scalar == "\"" || scalar == "'" || isBare(scalar) else {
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
    private func digit(_ scalar: Unicode.Scalar?, radix: Int) -> Int? {
        guard let scalar, scalar.isASCII else { return nil }
        return Swift.Character(scalar).hexDigitValue.flatMap { $0 < radix ? $0 : nil }
    }

    private mutating func data() throws(Plist.Error) -> Plist.Value {
        var bytes: [UInt8] = []
        while true {
            while let scalar = peek(), isSpace(scalar) {
                position += 1
            }
            if take(">") { return .data(bytes) }
            guard let high = digit(peek(), radix: 16), let low = digit(peek(1), radix: 16) else {
                throw .unknownFormat
            }
            bytes.append(UInt8(high << 4 | low))
            position += 2
        }
    }

    private func isBare(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
        case "a"..."z", "A"..."Z", "0"..."9", "_", "$", "/", ":", ".", "-": true
        default: false
        }
    }

    private mutating func string() throws(Plist.Error) -> Swift.String {
        if let quote = peek(), quote == "\"" || quote == "'" {
            position += 1
            return try quoted(by: quote)
        }
        let start = position
        while let scalar = peek(), isBare(scalar) {
            position += 1
        }
        guard position > start else { throw .unknownFormat }
        return Swift.String(decoding: units[start..<position], as: UTF16.self)
    }

    private mutating func quoted(by quote: Unicode.Scalar) throws(Plist.Error) -> Swift.String {
        var text: [UInt16] = []
        while position < units.count {
            if take(quote) {
                return Swift.String(decoding: text, as: UTF16.self)
            }
            if take("\\") {
                text.append(try escaped())
            } else {
                text.append(units[position])
                position += 1
            }
        }
        throw .unknownFormat
    }

    private mutating func escaped() throws(Plist.Error) -> UInt16 {
        guard position < units.count else { throw .unknownFormat }
        let unit = units[position]
        let scalar = Unicode.Scalar(unit)
        position += 1
        if let first = digit(scalar, radix: 8) {
            var code = first
            for _ in 0..<2 {
                guard let next = digit(peek(), radix: 8) else { break }
                code = code * 8 + next
                position += 1
            }
            return Plist.Text.Octal.unit(UInt8(truncatingIfNeeded: code))
        }
        switch scalar {
        case "U":
            var code = 0
            for _ in 0..<4 {
                guard let next = digit(peek(), radix: 16) else { break }
                code = code * 16 + next
                position += 1
            }
            return UInt16(code)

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
}

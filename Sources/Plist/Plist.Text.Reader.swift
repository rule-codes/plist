extension Plist.Text {

    struct Reader {
        private var rest: ArraySlice<UInt16>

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
        try read([])
    }

    private mutating func entries() throws(Plist.Error) -> Plist.Value {
        try read([Plist.Text.Container(entriesWithoutBraces: ())])
    }

    private mutating func read(_ containers: [Plist.Text.Container]) throws(Plist.Error) -> Plist.Value {
        var containers = containers
        var finished: Plist.Value?
        while true {
            if let value = finished {
                guard !containers.isEmpty else { return value }
                try add(value, to: &containers[containers.endIndex - 1])
                finished = nil
            } else if let isDictionary = containers.last?.isDictionary {
                if isDictionary {
                    guard try member(of: &containers[containers.endIndex - 1]) else {
                        finished = try close(containers.removeLast())
                        continue
                    }
                } else {
                    skip()
                    if take(")") {
                        finished = containers.removeLast().value
                        continue
                    }
                }
                finished = try start(&containers)
            } else {
                finished = try start(&containers)
            }
        }
    }

    private mutating func start(_ containers: inout [Plist.Text.Container]) throws(Plist.Error) -> Plist.Value? {
        let depth = containers.first?.isBraced == false ? containers.endIndex - 1 : containers.count
        guard depth < Plist.depth else { throw .unknownFormat }
        if take("{") {
            containers.append(Plist.Text.Container(dictionary: ()))
            return nil
        }
        if take("(") {
            containers.append(Plist.Text.Container(array: ()))
            return nil
        }
        if take("<") { return try data() }
        return .string(try string())
    }

    private mutating func member(of container: inout Plist.Text.Container) throws(Plist.Error) -> Bool {
        while true {
            skip()
            guard let unit = rest.first, unit == 0x22 || unit == 0x27 || isBare(unit) else { return false }
            let key: Swift.String
            do throws(Plist.Error) {
                key = try string()
            } catch {
                if error == .invalidString { throw error }
                return false
            }
            skip()
            if take(";") {
                container.members.set(key, .string(key))
                continue
            }
            guard take("=") else { throw .unknownFormat }
            skip()
            container.key = key
            return true
        }
    }

    private mutating func add(_ value: Plist.Value, to container: inout Plist.Text.Container) throws(Plist.Error) {
        if container.isDictionary {
            container.members.set(container.key, value)
            skip()
            guard take(";") else { throw .unknownFormat }
        } else {
            container.elements.append(value)
            skip()
            if take(",") { return }
            guard peek() == ")" else { throw .unknownFormat }
        }
    }

    private mutating func close(_ container: Plist.Text.Container) throws(Plist.Error) -> Plist.Value {
        if container.isBraced {
            guard take("}") else { throw .unknownFormat }
        }
        return container.value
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
                guard let text = Swift.String(validating: text + plain, as: UTF16.self) else { throw .invalidString }
                return text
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

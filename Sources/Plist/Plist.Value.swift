extension Plist {

    public enum Value: Sendable, Hashable {

        case string(String)

        case integer(Int128)

        case real(Double)

        case bool(Bool)

        case data([UInt8])

        case date(Double)

        case array([Self])

        case dictionary([(key: String, value: Self)])

        case null
    }
}

extension Plist.Value {
    public static func == (lhs: Plist.Value, rhs: Plist.Value) -> Bool {
        var pending: [(Plist.Value, Plist.Value)] = []
        var next: (Plist.Value, Plist.Value)? = (lhs, rhs)
        while let pair = next {
            switch pair {
            case (.string(let l), .string(let r)):
                guard l == r else { return false }

            case (.integer(let l), .integer(let r)):
                guard l == r else { return false }

            case (.real(let l), .real(let r)):
                guard l == r else { return false }

            case (.bool(let l), .bool(let r)):
                guard l == r else { return false }

            case (.data(let l), .data(let r)):
                guard l == r else { return false }

            case (.date(let l), .date(let r)):
                guard l == r else { return false }

            case (.array(let l), .array(let r)):
                guard l.count == r.count else { return false }
                pending.append(contentsOf: zip(l, r))

            case (.dictionary(let l), .dictionary(let r)):
                guard l.count == r.count else { return false }
                for (left, right) in zip(l, r) {
                    guard left.key == right.key else { return false }
                    pending.append((left.value, right.value))
                }

            case (.null, .null):
                break

            default:
                return false
            }
            next = pending.popLast()
        }
        return true
    }

    public func hash(into hasher: inout Hasher) {
        var pending: [Plist.Value] = []
        var next: Plist.Value? = self
        while let current = next {
            switch current {
            case .string(let value):
                hasher.combine(0)
                hasher.combine(value)

            case .integer(let value):
                hasher.combine(1)
                hasher.combine(value)

            case .real(let value):
                hasher.combine(2)
                hasher.combine(value)

            case .bool(let value):
                hasher.combine(3)
                hasher.combine(value)

            case .data(let value):
                hasher.combine(4)
                hasher.combine(value)

            case .date(let value):
                hasher.combine(5)
                hasher.combine(value)

            case .array(let value):
                hasher.combine(6)
                hasher.combine(value.count)
                pending.append(contentsOf: value.reversed())

            case .dictionary(let value):
                hasher.combine(7)
                hasher.combine(value.count)
                for element in value {
                    hasher.combine(element.key)
                }
                pending.append(contentsOf: value.reversed().lazy.map({ $0.value }))

            case .null:
                hasher.combine(8)
            }
            next = pending.popLast()
        }
    }
}

extension Plist.Value: ExpressibleByNilLiteral {
    @inlinable
    public init(nilLiteral: ()) {
        self = .null
    }
}

extension Plist.Value: ExpressibleByBooleanLiteral {
    @inlinable
    public init(booleanLiteral value: Bool) {
        self = .bool(value)
    }
}

extension Plist.Value: ExpressibleByIntegerLiteral {
    @inlinable
    public init(integerLiteral value: Int) {
        self = .integer(Int128(value))
    }
}

extension Plist.Value: ExpressibleByFloatLiteral {
    @inlinable
    public init(floatLiteral value: Double) {
        self = .real(value)
    }
}

extension Plist.Value: ExpressibleByStringLiteral {
    @inlinable
    public init(stringLiteral value: String) {
        self = .string(value)
    }
}

extension Plist.Value: ExpressibleByArrayLiteral {
    @inlinable
    public init(arrayLiteral elements: Plist.Value...) {
        self = .array(elements)
    }
}

extension Plist.Value: ExpressibleByDictionaryLiteral {
    @inlinable
    public init(dictionaryLiteral elements: (String, Plist.Value)...) {
        self = .dictionary(elements.map { ($0.0, $0.1) })
    }
}

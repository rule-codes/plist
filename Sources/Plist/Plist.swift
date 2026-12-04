public import Index

@dynamicMemberLookup
public struct Plist: Sendable, Hashable {
    @usableFromInline
    internal var raw: Value

    @inlinable
    public init(_ raw: Value) {
        self.raw = raw
    }
}

extension Plist {

    @inlinable
    public var value: Value {
        raw
    }
}

extension Plist {

    @inlinable
    public static func string(_ value: String) -> Plist {
        Plist(.string(value))
    }

    @inlinable
    public static func integer(_ value: Int64) -> Plist {
        Plist(.integer(value))
    }

    @inlinable
    public static func real(_ value: Double) -> Plist {
        Plist(.real(value))
    }

    @inlinable
    // swift-linter:disable:next bool public parameter
    // REASON: the Bool is the value the plist holds, as in `Plist.Value.bool`, not a flag that selects behaviour.
    public static func bool(_ value: Bool) -> Plist {
        Plist(.bool(value))
    }

    @inlinable
    public static func data(_ value: [UInt8]) -> Plist {
        Plist(.data(value))
    }

    @inlinable
    public static func date(secondsSinceReferenceDate: Double) -> Plist {
        Plist(.date(secondsSinceReferenceDate))
    }

    @inlinable
    public static func array(_ elements: [Plist]) -> Plist {
        Plist(.array(elements.map(\.raw)))
    }

    @inlinable
    public static func dictionary(_ members: [(String, Plist)]) -> Plist {
        Plist(.dictionary(members.map { ($0.0, $0.1.raw) }))
    }

    @inlinable
    public static var null: Plist {
        Plist(.null)
    }
}

extension Plist {

    @inlinable
    public var data: [UInt8]? {
        if case .data(let value) = raw { return value }
        return nil
    }

    @inlinable
    public var date: Double? {
        if case .date(let value) = raw { return value }
        return nil
    }

    @inlinable
    public var array: [Plist]? {
        if case .array(let value) = raw {
            return value.map { Plist($0) }
        }
        return nil
    }

    @inlinable
    public var dictionary: [(key: String, value: Plist)]? {
        if case .dictionary(let value) = raw {
            return value.map { (key: $0.key, value: Plist($0.value)) }
        }
        return nil
    }
}

extension Plist {

    @inlinable
    public subscript(key: String) -> Plist {
        guard case .dictionary(let members) = raw else {
            return .null
        }
        for member in members where member.key == key {
            return Plist(member.value)
        }
        return .null
    }

    @inlinable
    public subscript(index: Index<Plist>) -> Plist {
        guard case .array(let elements) = raw else {
            return .null
        }
        guard let position = Int(exactly: index), position < elements.count else {
            return .null
        }
        return Plist(elements[position])
    }

    @inlinable
    public subscript(dynamicMember member: String) -> Plist {
        self[member]
    }
}

extension Plist {

    @inlinable
    public var isString: Bool {
        if case .string = raw { return true }
        return false
    }

    @inlinable
    public var isInteger: Bool {
        if case .integer = raw { return true }
        return false
    }

    @inlinable
    public var isReal: Bool {
        if case .real = raw { return true }
        return false
    }

    @inlinable
    public var isBool: Bool {
        if case .bool = raw { return true }
        return false
    }

    @inlinable
    public var isData: Bool {
        if case .data = raw { return true }
        return false
    }

    @inlinable
    public var isDate: Bool {
        if case .date = raw { return true }
        return false
    }

    @inlinable
    public var isArray: Bool {
        if case .array = raw { return true }
        return false
    }

    @inlinable
    public var isDictionary: Bool {
        if case .dictionary = raw { return true }
        return false
    }

    @inlinable
    public var isNull: Bool {
        if case .null = raw { return true }
        return false
    }
}

extension Plist {

    @usableFromInline
    internal var typeName: String {
        switch raw {
        case .string: return "string"
        case .integer: return "integer"
        case .real: return "real"
        case .bool: return "bool"
        case .data: return "data"
        case .date: return "date"
        case .array: return "array"
        case .dictionary: return "dictionary"
        case .null: return "null"
        }
    }
}

extension Plist: ExpressibleByNilLiteral {
    @inlinable
    public init(nilLiteral: ()) {
        self.raw = .null
    }
}

extension Plist: ExpressibleByBooleanLiteral {
    @inlinable
    public init(booleanLiteral value: Bool) {
        self.raw = .bool(value)
    }
}

extension Plist: ExpressibleByIntegerLiteral {
    @inlinable
    public init(integerLiteral value: Int) {
        self.raw = .integer(Int64(value))
    }
}

extension Plist: ExpressibleByFloatLiteral {
    @inlinable
    public init(floatLiteral value: Double) {
        self.raw = .real(value)
    }
}

extension Plist: ExpressibleByStringLiteral {
    @inlinable
    public init(stringLiteral value: String) {
        self.raw = .string(value)
    }
}

extension Plist: ExpressibleByArrayLiteral {
    @inlinable
    public init(arrayLiteral elements: Plist.Value...) {
        self.raw = .array(elements)
    }
}

extension Plist: ExpressibleByDictionaryLiteral {
    public typealias Key = String

    @inlinable
    public init(dictionaryLiteral elements: (String, Plist.Value)...) {
        self.raw = .dictionary(elements.map { ($0.0, $0.1) })
    }
}

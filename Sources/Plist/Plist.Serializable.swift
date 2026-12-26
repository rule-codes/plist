extension Plist {

    public protocol Serializable: Sendable {

        static func serialize(_ value: Self) -> Plist

        static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self
    }
}

extension Plist.Serializable {

    @inlinable
    public init<Bytes>(
        plistBytes bytes: Bytes
    ) throws(Plist.Error)
    where Bytes: Swift.Collection<UInt8>, Bytes: Sendable {
        let plist = try Plist.parse(bytes)
        self = try Self.deserialize(plist)
    }
}

extension Plist.Serializable where Self: FixedWidthInteger {
    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self {
        let value = try Int64.deserialize(plist)
        guard let result = Self(exactly: value) else {
            throw .typeMismatch(expected: "integer (within \(Self.self) range)", got: "\(value)")
        }
        return result
    }
}

extension Int8: Plist.Serializable {
    public static func serialize(_ value: Self) -> Plist { .integer(Int64(value)) }
}

extension Int16: Plist.Serializable {
    public static func serialize(_ value: Self) -> Plist { .integer(Int64(value)) }
}

extension Int32: Plist.Serializable {
    public static func serialize(_ value: Self) -> Plist { .integer(Int64(value)) }
}

extension UInt8: Plist.Serializable {
    public static func serialize(_ value: Self) -> Plist { .integer(Int64(value)) }
}

extension UInt16: Plist.Serializable {
    public static func serialize(_ value: Self) -> Plist { .integer(Int64(value)) }
}

extension UInt32: Plist.Serializable {
    public static func serialize(_ value: Self) -> Plist { .integer(Int64(value)) }
}

extension Plist.Serializable where Self: RawRepresentable, RawValue: Plist.Serializable {
    public static func serialize(_ value: Self) -> Plist {
        RawValue.serialize(value.rawValue)
    }

    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self {
        let raw = try RawValue.deserialize(plist)
        guard let result = Self(rawValue: raw) else {
            throw .typeMismatch(expected: "\(Self.self)", got: "\(raw)")
        }
        return result
    }
}

extension Plist: Plist.Serializable {
    @inlinable
    public static func serialize(_ value: Plist) -> Plist {
        value
    }

    @inlinable
    public static func deserialize(_ plist: Plist) throws(Self.Error) -> Plist {
        plist
    }
}

extension String: Plist.Serializable {
    @inlinable
    public static func serialize(_ value: Self) -> Plist {
        .string(value)
    }

    @inlinable
    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self {
        guard case .string(let value) = plist.raw else {
            throw .typeMismatch(expected: "string", got: plist.typeName)
        }
        return value
    }
}

extension Int: Plist.Serializable {
    @inlinable
    public static func serialize(_ value: Self) -> Plist {
        .integer(Int64(value))
    }

    @inlinable
    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self {
        guard case .integer(let value) = plist.raw else {
            throw .typeMismatch(expected: "integer", got: plist.typeName)
        }
        guard let result = Int(exactly: value) else {
            throw .typeMismatch(expected: "integer (within Int range)", got: "integer (overflow)")
        }
        return result
    }
}

extension Int64: Plist.Serializable {
    @inlinable
    public static func serialize(_ value: Self) -> Plist {
        .integer(value)
    }

    @inlinable
    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self {
        guard case .integer(let value) = plist.raw else {
            throw .typeMismatch(expected: "integer", got: plist.typeName)
        }
        guard let result = Int64(exactly: value) else {
            throw .typeMismatch(expected: "integer (within Int64 range)", got: "\(value)")
        }
        return result
    }
}

extension Double: Plist.Serializable {
    @inlinable
    public static func serialize(_ value: Self) -> Plist {
        .real(value)
    }

    @inlinable
    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self {
        switch plist.raw {
        case .real(let value):
            return value

        case .integer(let value):
            return Double(value)

        default:
            throw .typeMismatch(expected: "real or integer", got: plist.typeName)
        }
    }
}

extension Bool: Plist.Serializable {
    @inlinable
    public static func serialize(_ value: Self) -> Plist {
        Plist(booleanLiteral: value)
    }

    @inlinable
    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self {
        guard case .bool(let value) = plist.raw else {
            throw .typeMismatch(expected: "bool", got: plist.typeName)
        }
        return value
    }
}

extension Array: Plist.Serializable where Element: Plist.Serializable {
    @inlinable
    public static func serialize(_ value: [Element]) -> Plist {
        Plist(.array(value.map { Element.serialize($0).raw }))
    }

    @inlinable
    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> [Element] {
        guard let array = plist.array else {
            throw .typeMismatch(expected: "array", got: plist.typeName)
        }
        var result: [Element] = []
        result.reserveCapacity(array.count)
        for element in array {
            result.append(try Element.deserialize(element))
        }
        return result
    }
}

extension Dictionary: Plist.Serializable where Key == String, Value: Plist.Serializable {
    @inlinable
    public static func serialize(_ value: [String: Value]) -> Plist {
        Plist(.dictionary(value.map { (key: $0.key, value: Value.serialize($0.value).raw) }))
    }

    @inlinable
    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> [String: Value] {
        guard let dict = plist.dictionary else {
            throw .typeMismatch(expected: "dictionary", got: plist.typeName)
        }
        var result: [String: Value] = [:]
        for member in dict {
            result[member.key] = try Value.deserialize(member.value)
        }
        return result
    }
}

extension Optional: Plist.Serializable where Wrapped: Plist.Serializable {
    @inlinable
    public static func serialize(_ value: Wrapped?) -> Plist {
        guard let value else {
            return .null
        }
        return Wrapped.serialize(value)
    }

    @inlinable
    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Wrapped? {
        if plist.isNull {
            return nil
        }
        return try Wrapped.deserialize(plist)
    }
}

extension Plist {

    public static func parse<Bytes>(
        _ bytes: Bytes
    ) throws(Self.Error) -> Plist
    where Bytes: Swift.Collection<UInt8>, Bytes: Sendable {
        switch Format.detect(bytes) {
        case .xml:
            return try XML.parse(bytes)

        case .binary:
            return try Binary.parse(bytes)

        case nil:
            return try Text.parse(bytes)
        }
    }

    @inlinable
    public static func parse(xml string: String) throws(Self.Error) -> Plist {
        try XML.parse(string)
    }
}

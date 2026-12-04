public import Async_Stream

extension Plist {

    @inlinable
    public static func parse<Bytes>(
        _ bytes: Bytes
    ) throws(Self.Error) -> Plist
    where Bytes: Swift.Collection<UInt8>, Bytes: Sendable {
        guard let format = Format.detect(bytes) else {
            throw .unknownFormat
        }

        switch format {
        case .xml:
            return try XML.parse(bytes)

        case .binary:
            return try Binary.parse(bytes)
        }
    }

    @inlinable
    public static func parse(xml string: String) throws(Self.Error) -> Plist {
        try XML.parse(string)
    }

    @inlinable
    public static func parse<Bytes>(
        binary bytes: Bytes
    ) throws(Self.Error) -> Plist
    where Bytes: Swift.Collection<UInt8> {
        try Binary.parse(bytes)
    }

    @inlinable
    public static func parse<S: AsyncSequence & Sendable>(
        collecting bytes: S
    ) async throws(Self.Error) -> Plist
    where S.Element == UInt8 {
        var buffer: [UInt8] = []
        do {
            for try await byte in bytes {
                buffer.append(byte)
            }
        } catch {
            throw .sourceSequenceFailure("\(error)")
        }
        return try parse(buffer)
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

    @inlinable
    public init<S: AsyncSequence & Sendable>(
        collecting bytes: S
    ) async throws(Plist.Error)
    where S.Element == UInt8 {
        let plist = try await Plist.parse(collecting: bytes)
        self = try Self.deserialize(plist)
    }
}

extension Plist {

    public struct Parse: Sendable {
        @usableFromInline
        internal init() {}
    }

    public static var parse: Parse { Parse() }
}

extension Plist.Parse {

    @inlinable
    public func callAsFunction<Bytes>(
        _ bytes: Bytes
    ) throws(Plist.Error) -> Plist
    where Bytes: Swift.Collection<UInt8>, Bytes: Sendable {
        guard let format = Plist.Format.detect(bytes) else {
            throw .unknownFormat
        }

        switch format {
        case .xml:
            return try Plist.XML.parse(bytes)

        case .binary:
            return try Plist.Binary.parse(bytes)
        }
    }

    @inlinable
    public func xml(_ string: String) throws(Plist.Error) -> Plist {
        try Plist.XML.parse(string)
    }

    @inlinable
    public func xml<Bytes>(
        _ bytes: Bytes
    ) throws(Plist.Error) -> Plist
    where Bytes: Swift.Collection<UInt8>, Bytes: Sendable {
        try Plist.XML.parse(bytes)
    }

    @inlinable
    public func binary<Bytes>(
        _ bytes: Bytes
    ) throws(Plist.Error) -> Plist
    where Bytes: Swift.Collection<UInt8> {
        try Plist.Binary.parse(bytes)
    }

    @inlinable
    public func collecting<S: AsyncSequence & Sendable>(
        _ bytes: S
    ) async throws(Plist.Error) -> Plist
    where S.Element == UInt8 {
        try await Plist.parse(collecting: bytes)
    }

    @inlinable
    public func stream<S: AsyncSequence & Sendable>(
        nd bytes: S
    ) -> Async.Stream<Result<Plist, Plist.Error>>
    where S.Element == UInt8 {
        Plist.ND.stream(bytes)
    }
}

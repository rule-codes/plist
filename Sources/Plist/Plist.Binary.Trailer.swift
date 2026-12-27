extension Plist.Binary {

    struct Trailer: Sendable {

        let offsetIntSize: UInt8

        let objectRefSize: UInt8

        let numObjects: UInt64

        let topObject: UInt64

        let offsetTableOffset: UInt64
    }
}

extension Plist.Binary.Trailer {

    static var size: Int { 32 }

    static func parse(from bytes: [UInt8]) throws(Plist.Error) -> Plist.Binary.Trailer {
        guard bytes.count >= size else {
            throw .invalidTrailer
        }

        var source = Plist.Binary.Source(bytes.suffix(size).dropFirst(6))
        let offsetIntSize = try source.byte()
        let objectRefSize = try source.byte()

        guard (1...8).contains(offsetIntSize), (1...8).contains(objectRefSize) else {
            throw .invalidTrailer
        }

        return Plist.Binary.Trailer(
            offsetIntSize: offsetIntSize,
            objectRefSize: objectRefSize,
            numObjects: try source.unsigned(8),
            topObject: try source.unsigned(8),
            offsetTableOffset: try source.unsigned(8)
        )
    }
}

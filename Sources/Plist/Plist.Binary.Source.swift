extension Plist.Binary {

    struct Source {
        private(set) var rest: ArraySlice<UInt8>
    }
}

extension Plist.Binary.Source {
    init(_ rest: ArraySlice<UInt8>) {
        self.rest = rest
    }

    mutating func byte() throws(Plist.Error) -> UInt8 {
        UInt8(truncatingIfNeeded: try unsigned(1))
    }

    mutating func unsigned(_ size: UInt8) throws(Plist.Error) -> UInt64 {
        try bytes(Int(size)).reduce(0) { $0 << 8 | UInt64($1) }
    }

    mutating func bytes(_ count: Int) throws(Plist.Error) -> ArraySlice<UInt8> {
        let bytes = rest.prefix(count)
        guard bytes.count == count else {
            throw .unexpectedEndOfData
        }
        rest = rest.dropFirst(count)
        return bytes
    }
}

internal import Byte
public import Stream

extension Plist {

    public enum ND: Sendable {}
}

extension Plist.ND {

    public static let decoder = Stream.Lines<Plist, Plist.Error> { line throws(Plist.Error) in
        try Plist.ND.parse(line)
    }

    static func parse(_ line: Span<Byte>) throws(Plist.Error) -> Plist {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(line.count)
        for index in line.indices {
            bytes.append(line[index].bitPattern)
        }
        guard !bytes.starts(with: Plist.Binary.magic) else {
            throw .unknownFormat
        }
        return try Plist.XML.parse(bytes)
    }
}

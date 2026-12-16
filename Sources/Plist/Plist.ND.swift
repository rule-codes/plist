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
        let binary: [UInt8] = [0x62, 0x70, 0x6C, 0x69, 0x73, 0x74]
        if line.count >= binary.count, binary.indices.allSatisfy({ line[$0].bitPattern == binary[$0] }) {
            throw .unknownFormat
        }
        let bytes = line.indices.map { line[$0].bitPattern }
        return try Plist.XML.parse(bytes)
    }
}

extension Plist {

    public enum Binary {}
}

extension Plist.Binary {

    static let magic: [UInt8] = [0x62, 0x70, 0x6C, 0x69, 0x73, 0x74]

    public static func parse<Bytes>(
        _ bytes: Bytes
    ) throws(Plist.Error) -> Plist
    where Bytes: Swift.Collection<UInt8> {
        let context = try Context([UInt8](bytes))
        return try context.parseRoot()
    }

    public static func serialize(_ plist: Plist) -> [UInt8] {
        let writer = Writer()
        writer.write(plist)
        return writer.bytes
    }
}

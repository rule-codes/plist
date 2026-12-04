extension Plist {

    public enum Binary {}
}

extension Plist.Binary {

    public static func parse<Bytes>(
        _ bytes: Bytes
    ) throws(Plist.Error) -> Plist
    where Bytes: Swift.Collection<UInt8> {
        let context = try Context(bytes)
        return try context.parseRoot()
    }

    public static func serialize(_ plist: Plist) -> [UInt8] {
        let writer = Writer()
        writer.write(plist)
        return writer.bytes
    }
}

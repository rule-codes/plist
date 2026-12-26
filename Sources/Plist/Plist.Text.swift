extension Plist {

    enum Text {}
}

extension Plist.Text {
    static func parse(_ bytes: some Swift.Collection<UInt8>) throws(Plist.Error) -> Plist {
        guard !bytes.isEmpty, let text = Plist.Encoding(of: bytes).text(of: bytes) else {
            throw .unknownFormat
        }
        var reader = Reader(text)
        return Plist(try reader.document())
    }
}

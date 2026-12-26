extension Plist {

    public enum Format: Sendable, Hashable {

        case xml

        case binary
    }
}

extension Plist.Format {

    public static func detect<Bytes>(_ bytes: Bytes) -> Plist.Format?
    where Bytes: Swift.Collection<UInt8> {
        if bytes.starts(with: [0x62, 0x70, 0x6C, 0x69, 0x73, 0x74]) {
            return .binary
        }

        let encoding = Plist.Encoding(of: bytes)
        guard encoding.width == .one || encoding.isMarked else { return nil }

        let text = encoding.units(of: bytes).drop(while: isSpace)
        guard text.first == 0x3C else { return nil }

        let rest = text.dropFirst().drop { unit in
            isSpace(unit) || Unicode.Scalar(unit).map { Swift.Character($0).isHexDigit } == true
        }
        return rest.first == 0x3E ? nil : .xml
    }

    private static func isSpace(_ unit: UInt16) -> Bool {
        unit == 0x20 || (0x09...0x0D).contains(unit)
    }
}

extension Plist {

    struct Encoding {
        let skipped: UInt8
        let width: Width
    }
}

extension Plist.Encoding {
    init(of bytes: some Swift.Collection<UInt8>) {
        let head = Swift.Array(bytes.prefix(3))
        if head.starts(with: [0xEF, 0xBB, 0xBF]) {
            self.init(skipped: 3, width: .one)
        } else if head.starts(with: [0xFF, 0xFE]) {
            self.init(skipped: 2, width: .little)
        } else if head.starts(with: [0xFE, 0xFF]) {
            self.init(skipped: 2, width: .big)
        } else if head.count >= 2, head[0] == 0 {
            self.init(skipped: 0, width: .big)
        } else if head.count >= 2, head[1] == 0 {
            self.init(skipped: 0, width: .little)
        } else {
            self.init(skipped: 0, width: .one)
        }
    }

    var isMarked: Bool { skipped > 0 }

    func units(of bytes: some Swift.Collection<UInt8>) -> [UInt16] {
        let body = bytes.dropFirst(Int(skipped))
        guard width != .one else { return body.map { UInt16($0) } }
        var units: [UInt16] = []
        units.reserveCapacity(body.count / 2)
        var first: UInt8?
        for byte in body {
            guard let earlier = first else {
                first = byte
                continue
            }
            let (high, low) = width == .big ? (earlier, byte) : (byte, earlier)
            units.append(UInt16(high) << 8 | UInt16(low))
            first = nil
        }
        return units
    }

    func text(of bytes: some Swift.Collection<UInt8>) -> Swift.String? {
        let body = bytes.dropFirst(Int(skipped))
        guard width != .one else {
            return Swift.String(validating: body, as: UTF8.self)
        }
        guard body.count.isMultiple(of: 2) else { return nil }
        return Swift.String(validating: units(of: bytes), as: UTF16.self)
    }
}

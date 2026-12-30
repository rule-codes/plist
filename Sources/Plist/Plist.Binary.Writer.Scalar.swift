extension Plist.Binary.Writer {

    enum Scalar: Hashable {
        case string(Plist.Spelling)
        case integer(Int128)
        case real(UInt64)
        case bool(Bool)
        case data([UInt8])
        case date(UInt64)
        case null
    }
}

extension Plist.Binary.Writer.Scalar {
    init?(_ value: Plist.Value) {
        switch value {
        case .string(let text) where text.utf8.count < 64: self = .string(Plist.Spelling(text))
        case .data(let data) where data.count < 64: self = .data(data)
        case .real(let number): self = .real(number.bitPattern)
        case .date(let seconds): self = .date(seconds.bitPattern)
        case .integer(let number): self = .integer(number)
        case .bool(let flag): self = .bool(flag)
        case .null: self = .null
        case .string, .data, .array, .dictionary: return nil
        }
    }
}

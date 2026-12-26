extension Int64 {

    @inlinable
    public init?(_ plist: Plist) {
        guard case .integer(let value) = plist.raw else { return nil }
        guard let result = Int64(exactly: value) else { return nil }
        self = result
    }
}

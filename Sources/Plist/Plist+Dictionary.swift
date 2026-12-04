extension Dictionary {

    /// The members of a dictionary plist by key; for a duplicate key the last member wins.
    @inlinable
    public init?(_ plist: Plist) where Key == String, Value == Plist {
        guard let members = plist.dictionary else { return nil }
        var result: [String: Plist] = [:]
        for member in members {
            result[member.key] = member.value
        }
        self = result
    }
}

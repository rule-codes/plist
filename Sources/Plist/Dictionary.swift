extension Dictionary {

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

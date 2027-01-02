public import Plist

extension Plist {

    public enum Laws {}
}

extension Plist.Laws {

    @inlinable
    public static func identity<Value: Plist.Serializable & Equatable>(
        _ value: Value
    ) throws(Plist.Error) -> Bool {
        try Value.deserialize(Value.serialize(value)) == value
    }
}

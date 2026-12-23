public import Foundation
public import Plist

extension Data: Plist.Serializable {
    public static func serialize(_ value: Self) -> Plist {
        .data([UInt8](value))
    }

    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self {
        guard let bytes = plist.data else { throw .typeMismatch(expected: "data", got: plist.typeName) }
        return Data(bytes)
    }
}

public import Foundation
public import Plist

extension URL: Plist.Serializable {
    public static func serialize(_ value: Self) -> Plist {
        .string(value.absoluteString)
    }

    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self {
        let text = try String.deserialize(plist)
        guard let url = URL(string: text) else { throw .typeMismatch(expected: "URL", got: text) }
        return url
    }
}

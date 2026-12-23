public import Foundation
public import Plist

extension Date: Plist.Serializable {
    public static func serialize(_ value: Self) -> Plist {
        .date(secondsSinceReferenceDate: value.timeIntervalSinceReferenceDate)
    }

    public static func deserialize(_ plist: Plist) throws(Plist.Error) -> Self {
        guard let seconds = plist.date else { throw .typeMismatch(expected: "date", got: plist.typeName) }
        return Date(timeIntervalSinceReferenceDate: seconds)
    }
}

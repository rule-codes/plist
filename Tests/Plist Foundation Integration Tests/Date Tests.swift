import Foundation
import Plist
import Plist_Foundation_Integration
import Testing

@Suite
struct `Date Tests` {
    @Test
    func `a date survives binary bytes`() throws {
        let value = Date(timeIntervalSinceReferenceDate: 12.5)
        #expect(try Date(plistBytes: Date.serialize(value).serialize(format: .binary)) == value)
    }

    @Test
    func `a value of another kind is refused with both kinds named`() {
        #expect(throws: Plist.Error.typeMismatch(expected: "date", got: "string")) { try Date.deserialize("a") }
    }
}

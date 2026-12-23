import Foundation
import Plist
import Plist_Foundation_Integration
import Testing

@Suite
struct `Data Tests` {
    @Test
    func `data survives binary bytes`() throws {
        let value = Data([0, 1, 255])
        #expect(try Data(plistBytes: Data.serialize(value).serialize(format: .binary)) == value)
    }

    @Test
    func `a value of another kind is refused with both kinds named`() {
        #expect(throws: Plist.Error.typeMismatch(expected: "data", got: "string")) { try Data.deserialize("a") }
    }
}

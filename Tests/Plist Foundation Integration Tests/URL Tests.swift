import Foundation
import Plist
import Plist_Foundation_Integration
import Testing

@Suite
struct `URL Tests` {
    @Test
    func `an address survives binary bytes`() throws {
        let value = try #require(URL(string: "https://example.com/a?b=c"))
        #expect(try URL(plistBytes: URL.serialize(value).serialize(format: .binary)) == value)
    }

    @Test
    func `a value of another kind is refused with both kinds named`() {
        #expect(throws: Plist.Error.typeMismatch(expected: "string", got: "integer")) { try URL.deserialize(1) }
        #expect(throws: Plist.Error.typeMismatch(expected: "URL", got: "")) { try URL.deserialize("") }
    }
}

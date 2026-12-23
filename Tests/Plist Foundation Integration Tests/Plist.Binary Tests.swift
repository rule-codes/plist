import Foundation
import Plist
import Testing

@Suite
struct `Plist.Binary Tests` {
    @Test(arguments: [0, 127, 128, 255, 65535, 4_294_967_295, .max, -1, -7, -129, -40000, .min] as [Int64])
    func `an integer means the same to Foundation in both directions`(value: Int64) throws {
        let ours = Data(try Plist.array([.integer(value)]).serialize(format: .binary))
        #expect(try PropertyListDecoder().decode([Int64].self, from: ours) == [value])
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        #expect(try Plist.parse([UInt8](encoder.encode([value]))) == .array([.integer(value)]))
    }
}

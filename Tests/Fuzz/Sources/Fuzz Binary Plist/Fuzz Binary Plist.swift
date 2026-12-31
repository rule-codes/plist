import Fuzz_Support
import Memory_Peak_Test_Support
import Plist

/// Reads a binary property list, within a fixed multiple of the input's size in memory. What was read is written and
/// reads back as the same value. Objects that several others share make a small file stand for up to four million values,
/// which the reader allows; writing those takes seconds, so only a value of at most 65 536 is written.
@c(LLVMFuzzerTestOneInput)
public func fuzz(_ data: UnsafePointer<UInt8>?, _ size: Int) -> CInt {
    let bytes = unsafe input(data, size)

    let plist: Plist
    do throws(Plist.Error) {
        plist = try Memory.Peak.within(Cardinal(UInt(16_384 + bytes.count * 1_024))) { () throws(Plist.Error) in
            try Plist.Binary.parse(bytes)
        }
    } catch {
        return 0
    }
    guard holds(plist, atMost: 1 << 16) else { return 0 }
    written(plist, { Plist.Binary.serialize($0) }, { bytes throws(Plist.Error) in try Plist.Binary.parse(bytes) })
    return 0
}

/// Whether a property list holds at most `limit` values, each counted where it stands.
private func holds(_ plist: Plist, atMost limit: Int) -> Bool {
    var count = 0
    var open = [plist.value]
    while let value = open.popLast() {
        count += 1
        switch value {
        case .array(let elements):
            guard count + open.count + elements.count <= limit else { return false }
            open += elements

        case .dictionary(let members):
            guard count + open.count + members.count <= limit else { return false }
            open += members.map(\.value)

        default:
            break
        }
    }
    return true
}

import Fuzz_Support
import Memory_Peak_Test_Support
import Plist

/// Reads a property list in the text format, within a fixed multiple of the input's size in memory. Nothing writes that
/// format; what was read is written as a binary property list, and reads back as the same value.
@c(LLVMFuzzerTestOneInput)
public func fuzz(_ data: UnsafePointer<UInt8>?, _ size: Int) -> CInt {
    let bytes = unsafe input(data, size)
    guard Plist.Format.detect(bytes) == nil else { return 0 }

    let plist: Plist
    do throws(Plist.Error) {
        plist = try Memory.Peak.within(Cardinal(UInt(16_384 + bytes.count * 1_024))) { () throws(Plist.Error) in
            try Plist.parse(bytes)
        }
    } catch {
        return 0
    }
    written(plist, { Plist.Binary.serialize($0) }, { bytes throws(Plist.Error) in try Plist.Binary.parse(bytes) })
    return 0
}

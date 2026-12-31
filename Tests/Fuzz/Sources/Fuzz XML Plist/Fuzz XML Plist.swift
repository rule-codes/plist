import Fuzz_Support
import Memory_Peak_Test_Support
import Plist

/// Reads an XML property list, within a fixed multiple of the input's size in memory. What was read is written, as XML
/// and as a binary property list, and reads back as the same value.
@c(LLVMFuzzerTestOneInput)
public func fuzz(_ data: UnsafePointer<UInt8>?, _ size: Int) -> CInt {
    let bytes = unsafe input(data, size)

    let plist: Plist
    do throws(Plist.Error) {
        plist = try Memory.Peak.within(Cardinal(UInt(16_384 + bytes.count * 1_024))) { () throws(Plist.Error) in
            try Plist.XML.parse(bytes)
        }
    } catch {
        return 0
    }
    written(
        plist,
        { plist throws(Plist.Error) in try Plist.XML.serialize(plist) },
        { bytes throws(Plist.Error) in try Plist.XML.parse(bytes) }
    )
    written(plist, { Plist.Binary.serialize($0) }, { bytes throws(Plist.Error) in try Plist.Binary.parse(bytes) })
    return 0
}

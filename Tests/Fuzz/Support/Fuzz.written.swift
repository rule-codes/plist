public import Plist

/// Writes a value that was read, reads it again, and traps where the second is another value or is written with other
/// bytes. A number that is no number is equal to none, so there the bytes alone decide.
public func written(
    _ plist: Plist,
    _ write: (Plist) throws(Plist.Error) -> [UInt8],
    _ read: ([UInt8]) throws(Plist.Error) -> Plist
) {
    do throws(Plist.Error) {
        let bytes = try write(plist)
        let again = try read(bytes)
        require(again == plist || plist != plist, "a written value reads as another value")
        let rewritten = try write(again)
        require(rewritten == bytes, "a value is written in two ways")
    } catch {
        fatalError("a value that was read is not written and read again: \(error)")
    }
}

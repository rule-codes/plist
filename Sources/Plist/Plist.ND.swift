public import Async_Stream

extension Plist {

    public enum ND: Sendable {}
}

extension Plist.ND {

    @inlinable
    public static func stream<S: AsyncSequence & Sendable>(
        _ bytes: S
    ) -> Async.Stream<Result<Plist, Plist.Error>>
    where S.Element == UInt8 {
        Async.Stream {
            var iterator = bytes.makeAsyncIterator()
            let state = State { () async -> Result<UInt8?, Plist.Error> in
                do throws(S.Failure) {
                    return .success(try await iterator.next(isolation: #isolation))
                } catch {
                    return .failure(.sourceSequenceFailure("\(error)"))
                }
            }
            return Async.Stream<Result<Plist, Plist.Error>>.Iterator {
                await state.next()
            }
        }
    }
}

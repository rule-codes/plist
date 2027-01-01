import Byte
import Standard_Library_Extensions_Test_Support
import Stream
import Stream_Test_Support
import Testing

@testable import Plist

private typealias Messages = Stream.Messages<Stream.Memory.Reader, Stream.Lines<Plist, Plist.Error>>

private func bytes(_ text: String) -> [Byte] {
    text.utf8.map { Byte(bitPattern: $0) }
}

private func list(_ value: Int) -> String {
    #"<?xml version="1.0"?><plist version="1.0"><integer>\#(value)</integer></plist>"#
}

private let examples: [(bytes: [Byte], message: Result<Plist, Plist.Error>)] = [
    (bytes(list(1) + "\n"), .success(.integer(1))),
    (bytes(list(2) + "\r\n"), .success(.integer(2))),
    (bytes("bplist00abc\n"), .failure(.unknownFormat)),
    (bytes(list(3) + "\n"), .success(.integer(3))),
]

enum `Plist.ND Tests` {}

extension `Plist.ND Tests` {
    @Suite(.hang)
    struct Test {

        @Test
        func `The decoder keeps the laws of a stream`() async {
            #expect(await Stream.Laws.pieces(of: Plist.ND.decoder, examples) == nil)
            #expect(await Stream.Laws.limit(of: Plist.ND.decoder, examples[1]) == nil)
            #expect(await Stream.Laws.skipping(of: Plist.ND.decoder, bytes("\r\n"), examples[0]) == nil)
            for example in examples {
                #expect(await Stream.Laws.surrender(of: Plist.ND.decoder, example) == nil)
            }
        }

        @Test
        func `A binary list between two good lines fails alone`() async throws {
            let pair = Stream.Memory.pair()
            let input = bytes(list(1) + "\nbplist00abc\n" + list(2))
            #expect(await Stream.Laws.finish(pair.first.writer, sending: input) == nil)
            var messages = Messages(pair.second.reader, Plist.ND.decoder, limit: 4096)
            #expect(try await messages.next() == .success(.integer(1)))
            #expect(try await messages.next() == .failure(.unknownFormat))
            #expect(try await messages.next() == .success(.integer(2)))
            #expect(try await messages.next() == nil)
        }

        @Test
        func `A source that fails after the first of two lists is a failure, not an end`() async throws {
            let pair = Stream.Memory.pair()
            var writer = pair.first.writer
            let second = list(2)
            try await Stream.Laws.send(&writer, bytes(list(1) + "\n" + second.prefix(20)))
            await writer.close()
            var messages = Messages(pair.second.reader, Plist.ND.decoder, limit: 4096)
            #expect(try await messages.next() == .success(.integer(1)))
            do throws(Messages.Failure) {
                _ = try await messages.next()
                Issue.record("the failed source looked like a list or an end")
            } catch {
                let cut = if case .below(.cut) = error { true } else { false }
                #expect(cut)
            }
        }

        @Test
        func `An end inside a list throws`() async throws {
            let pair = Stream.Memory.pair()
            let second = list(2)
            let input = bytes(list(1) + "\n" + second.prefix(50))
            #expect(await Stream.Laws.finish(pair.first.writer, sending: input) == nil)
            var messages = Messages(pair.second.reader, Plist.ND.decoder, limit: 4096)
            #expect(try await messages.next() == .success(.integer(1)))
            do throws(Messages.Failure) {
                _ = try await messages.next()
                Issue.record("a cut list looked like a list or an end")
            } catch {
                let failed = if case .message = error { true } else { false }
                #expect(failed)
            }
        }

        @Test
        func `A carriage return inside a line goes to the parser`() async throws {
            let pair = Stream.Memory.pair()
            let input = bytes(#"<?xml version="1.0"?><plist version="1.0"><string>a"# + "\r" + #"b</string></plist>"# + "\n")
            #expect(await Stream.Laws.finish(pair.first.writer, sending: input) == nil)
            var messages = Messages(pair.second.reader, Plist.ND.decoder, limit: 4096)
            #expect(try await messages.next() == .success(.string("a\nb")))
            #expect(try await messages.next() == nil)
        }
    }
}

import Foundation
import Plist
import Testing

private func onSmallStack(_ work: @escaping @Sendable () -> Void) {
    let finished = DispatchSemaphore(value: 0)
    let thread = Thread {
        work()
        finished.signal()
    }
    thread.stackSize = 512 * 1024
    thread.start()
    finished.wait()
}

private func bigEndian(_ value: Int) -> [UInt8] {
    (0..<8).map { UInt8(truncatingIfNeeded: value >> (56 - 8 * $0)) }
}

private func file(_ body: [UInt8], offsets: [Int]) -> [UInt8] {
    var bytes = Array("bplist00".utf8) + body
    let table = bytes.count
    for offset in offsets {
        bytes += bigEndian(offset)
    }
    bytes += [0, 0, 0, 0, 0, 0, 8, 4]
    bytes += bigEndian(offsets.count) + bigEndian(0) + bigEndian(table)
    return bytes
}

private func reference(_ index: Int) -> [UInt8] {
    Array(bigEndian(index).suffix(4))
}

private func count(_ type: UInt8, _ count: Int) -> [UInt8] {
    [type | 0x0F, 0x13] + bigEndian(count)
}

private func doubling(levels: Int) -> [UInt8] {
    var body: [UInt8] = []
    var offsets: [Int] = []
    for level in 0..<levels {
        offsets.append(8 + body.count)
        body += [0xA2] + reference(level + 1) + reference(level + 1)
    }
    offsets.append(8 + body.count)
    body += [0x09]
    return file(body, offsets: offsets)
}

private func sharedOffset(entries: Int, length: Int) -> [UInt8] {
    var body = count(0xA0, entries)
    for entry in 0..<entries {
        body += reference(entry + 1)
    }
    let string = 8 + body.count
    body += count(0x50, length) + [UInt8](repeating: 0x61, count: length)
    return file(body, offsets: [8] + [Int](repeating: string, count: entries))
}

private func overlapping(entries: Int) -> [UInt8] {
    var body = count(0xA0, entries)
    for entry in 0..<entries {
        body += reference(entry + 1)
    }
    let first = 8 + body.count
    var offsets = [8]
    for entry in 0..<entries {
        offsets.append(first + entry * 10)
        body += count(0x40, (entries - entry - 1) * 10)
    }
    return file(body, offsets: offsets)
}

private func claiming(levels: Int, items: Int) -> [UInt8] {
    var body: [UInt8] = []
    var offsets: [Int] = []
    for level in 0..<levels {
        offsets.append(8 + body.count)
        body += count(0xA0, items) + reference(level + 1)
    }
    body += [UInt8](repeating: 0, count: items * 4)
    offsets.append(8 + body.count)
    body += [0x09]
    return file(body, offsets: offsets)
}

private func chain(levels: Int) -> [UInt8] {
    var body: [UInt8] = []
    var offsets: [Int] = []
    for level in 0..<levels - 1 {
        offsets.append(8 + body.count)
        body += [0xA1] + reference(level + 1)
    }
    offsets.append(8 + body.count)
    body += [0xA0]
    return file(body, offsets: offsets)
}

private func use(_ plist: Plist) {
    #expect(plist == plist)
    #expect(Set([plist]).contains(plist))
    #expect(throws: Never.self) {
        let binary = try Plist.parse(plist.serialize(format: .binary))
        #expect(binary == plist)
        let xml = try Plist.parse(plist.serialize(format: .xml))
        #expect(xml == plist)
    }
}

@Suite
struct `Plist Cost Tests` {
    @Test(.timeLimit(.minutes(1)))
    func `Arrays that each hold the next one twice are refused`() {
        onSmallStack {
            #expect(throws: Plist.Error.excessiveExpansion) { try Plist.parse(doubling(levels: 40)) }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `A few arrays that each hold the next one twice are read and used`() {
        onSmallStack {
            #expect(throws: Never.self) { use(try Plist.parse(doubling(levels: 10))) }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Many entries at one large string are refused`() {
        onSmallStack {
            #expect(throws: Plist.Error.excessiveExpansion) {
                try Plist.parse(sharedOffset(entries: 10_000, length: 100_000))
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `A few entries at one string are read and used`() {
        onSmallStack {
            #expect(throws: Never.self) { use(try Plist.parse(sharedOffset(entries: 20, length: 1_000))) }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Many objects over the same bytes are refused`() {
        onSmallStack {
            #expect(throws: Plist.Error.excessiveExpansion) { try Plist.parse(overlapping(entries: 10_000)) }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Nested arrays that each claim many items end with an error`() {
        onSmallStack {
            #expect(throws: Plist.Error.self) { try Plist.parse(claiming(levels: 500, items: 200_000)) }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `512 nested binary arrays are read and used`() {
        onSmallStack {
            #expect(throws: Never.self) { use(try Plist.parse(chain(levels: 512))) }
            #expect(throws: Plist.Error.self) { try Plist.parse(chain(levels: 513)) }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `512 nested text arrays and dictionaries are read and used`() {
        onSmallStack {
            for (open, close) in [("(", ")"), ("{a=", ";}")] {
                let inner = open == "(" ? "()" : "{}"
                let text = String(repeating: open, count: 511) + inner + String(repeating: close, count: 511)
                #expect(throws: Never.self) { use(try Plist.parse(Array(text.utf8))) }
                let deeper = open + text + close
                #expect(throws: Plist.Error.self) { try Plist.parse(Array(deeper.utf8)) }
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `512 nested XML arrays and dictionaries are read and used`() {
        onSmallStack {
            for (open, close) in [("<array>", "</array>"), ("<dict><key>a</key>", "</dict>")] {
                let inner = open == "<array>" ? "<array/>" : "<dict/>"
                let text =
                    "<plist version=\"1.0\">" + String(repeating: open, count: 511) + inner
                    + String(repeating: close, count: 511) + "</plist>"
                #expect(throws: Never.self) { use(try Plist.parse(Array(text.utf8))) }
            }
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Objects Foundation shares are read`() throws {
        let long = String(repeating: "shared ", count: 500)
        let item: [String: Any] = ["name": long, "data": Data(repeating: 7, count: 2_000), "count": 12]
        let written = try PropertyListSerialization.data(
            fromPropertyList: [Any](repeating: item, count: 500),
            format: .binary,
            options: 0
        )
        let plist = try Plist.parse([UInt8](written))
        #expect(plist.array?.count == 500)
        #expect(plist[499].name == Plist.string(long))
    }

    @Test(.timeLimit(.minutes(1)))
    func `A long string held many times is read back as written`() throws {
        let plist = Plist.array([Plist](repeating: .string(String(repeating: "a", count: 10_000)), count: 1_000))
        #expect(try Plist.parse(plist.serialize(format: .binary)) == plist)
    }
}

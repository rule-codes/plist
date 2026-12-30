import Plist
import Random
import Testing

@Suite
struct `Plist.Serialize Tests` {
    private static let formats: [Plist.Format] = [.xml, .binary]

    @Test(arguments: formats)
    func `each spelling of a text comes back as it was written`(format: Plist.Format) throws {
        let texts = ["\u{E9}", "e\u{301}", "\u{E9}", "\u{212B}", "\u{C5}"]
        let list = Plist.Value.array(texts.map { .string($0) })
        try Self.expectSame(list, format)
        try Self.expectSame(.dictionary(texts.dropFirst().map { (key: $0, value: .string($0)) }.dropLast(2)), format)
    }

    @Test(arguments: formats)
    func `negative zero comes back`(format: Plist.Format) throws {
        try Self.expectSame(.array([.real(0.0), .real(-0.0), .real(0.0)]), format)
    }

    @Test
    func `a date and a number that is none keep their bits in binary`() throws {
        let numbers = [0.0, -0.0, -Double.nan, Double(nan: 5, signaling: false), .nan]
        try Self.expectSame(.array(numbers.flatMap { [.real($0), .date($0)] }), .binary)
    }

    @Test
    func `a number that is none is written to XML as nan`() throws {
        for number in [Double.nan, -.nan, .signalingNaN, Double(nan: 5, signaling: false)] {
            let read = try Plist.parse(Plist(.real(number)).serialize(format: .xml))
            #expect(Double(read)?.isNaN == true)
        }
    }

    @Test
    func `equal values are written once, unequal bits apart`() {
        let once = Plist.Binary.serialize(Plist(.array([.real(-0.0), .real(-0.0)])))
        let apart = Plist.Binary.serialize(Plist(.array([.real(0.0), .real(-0.0)])))
        #expect(apart.count == once.count + 10)
    }

    @Test(arguments: formats, 0..<500 as Range<UInt64>)
    func `a random value comes back identical`(format: Plist.Format, seed: UInt64) throws {
        var random = Random.Seeded(seed: seed)
        try Self.expectSame(Self.value(depth: 4, format, &random), format)
    }
}

extension `Plist.Serialize Tests` {
    private static func expectSame(_ value: Plist.Value, _ format: Plist.Format) throws {
        let read = try Plist.parse(Plist(value).serialize(format: format)).value
        #expect(isIdentical(read, value), "\(value) came back as \(read)")
    }

    private static func isIdentical(_ left: Plist.Value, _ right: Plist.Value) -> Bool {
        switch (left, right) {
        case (.string(let left), .string(let right)): left.utf8.elementsEqual(right.utf8)
        case (.real(let left), .real(let right)): left.bitPattern == right.bitPattern
        case (.date(let left), .date(let right)): left.bitPattern == right.bitPattern
        case (.array(let left), .array(let right)): left.elementsEqual(right, by: isIdentical)

        case (.dictionary(let left), .dictionary(let right)):
            left.elementsEqual(right) { $0.key.utf8.elementsEqual($1.key.utf8) && isIdentical($0.value, $1.value) }

        default: left == right
        }
    }

    private static func value(depth: Int, _ format: Plist.Format, _ random: inout Random.Seeded) -> Plist.Value {
        switch Int.random(in: 0..<(depth > 0 ? 9 : 7), using: &random) {
        case 0: return .string(text(&random))
        case 1: return .integer(integer(&random))
        case 2: return .real(real(format, &random))
        case 3: return .bool(Bool.random(using: &random))
        case 4: return .data((0..<Int.random(in: 0..<80, using: &random)).map { _ in UInt8.random(in: .min ... .max, using: &random) })
        case 5: return .date(date(format, &random))
        case 6: return format == .binary ? .null : .string("")

        case 7:
            return .array((0..<Int.random(in: 0..<6, using: &random)).map { _ in value(depth: depth - 1, format, &random) })

        default:
            var members: [(key: String, value: Plist.Value)] = []
            for _ in 0..<Int.random(in: 0..<6, using: &random) {
                let key = text(&random)
                guard !members.contains(where: { $0.key.utf8.elementsEqual(key.utf8) }) else { continue }
                members.append((key: key, value: value(depth: depth - 1, format, &random)))
            }
            return .dictionary(members)
        }
    }

    private static func text(_ random: inout Random.Seeded) -> String {
        let pieces = [
            "a", "Z", " ", "\n", "\r", "\t", "<", ">", "&", "]]>", "\"", "'", "e", "\u{301}", "\u{323}", "\u{E9}", "\u{212B}", "\u{C5}",
            "\u{7F}", "\u{85}", "\u{2028}", "\u{4E16}", "\u{1F30D}", "<!DOCTYPE a>",
        ]
        let count = Int.random(in: 0..<(Bool.random(using: &random) ? 3 : 90), using: &random)
        return (0..<count).map { _ in pieces[Int.random(in: pieces.indices, using: &random)] }.joined()
    }

    private static func integer(_ random: inout Random.Seeded) -> Int128 {
        let bits = random.next() >> UInt64.random(in: 0..<64, using: &random)
        return Bool.random(using: &random) ? Int128(bits) : -Int128(bits >> 1)
    }

    private static func real(_ format: Plist.Format, _ random: inout Random.Seeded) -> Double {
        switch Int.random(in: 0..<4, using: &random) {
        case 0: return [0.0, -0.0, .infinity, -.infinity, .nan, .leastNonzeroMagnitude][Int.random(in: 0..<6, using: &random)]
        case 1: return Double(Int64(bitPattern: random.next()) >> Int64.random(in: 0..<64, using: &random))

        default:
            let number = Double(bitPattern: random.next())
            return format == .xml && number.isNaN ? .nan : number
        }
    }

    private static func date(_ format: Plist.Format, _ random: inout Random.Seeded) -> Double {
        guard format == .xml else { return Double(bitPattern: random.next()) }
        let seconds = Double.random(in: 16_777_216..<8_000_000_000, using: &random)
        return Bool.random(using: &random) ? seconds : seconds.rounded()
    }
}

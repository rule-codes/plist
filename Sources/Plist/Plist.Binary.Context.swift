extension Plist.Binary {

    final class Context {
        let bytes: [UInt8]
        let trailer: Trailer
        let offsets: [Int]
        var parsedObjects: [UInt64: (value: Plist.Value, height: Int)] = [:]

        var objectsInProgress: Set<UInt64> = []

        init(_ bytes: [UInt8]) throws(Plist.Error) {
            self.bytes = bytes

            try Self.validateMagic(bytes)

            self.trailer = try Trailer.parse(from: bytes)

            self.offsets = try Self.parseOffsetTable(bytes, trailer: trailer)
        }
    }
}

extension Plist.Binary.Context {
    func parseRoot() throws(Plist.Error) -> Plist {
        Plist(try parseObject(at: trailer.topObject).value)
    }
}

extension Plist.Binary.Context {
    static func validateMagic(_ bytes: [UInt8]) throws(Plist.Error) {
        guard bytes.count >= 8, bytes.starts(with: Plist.Binary.magic) else {
            throw .invalidMagic
        }

        var source = Plist.Binary.Source(bytes.dropFirst(6))
        let v0 = try source.byte()
        let v1 = try source.byte()

        guard v0 == 0x30 else {
            throw .unsupportedVersion("\(v0)\(v1)")
        }

        guard v1 == 0x30 || v1 == 0x31 else {
            throw .unsupportedVersion("0\(Character(UnicodeScalar(v1)))")
        }
    }
}

extension Plist.Binary.Context {
    static func parseOffsetTable(
        _ bytes: [UInt8],
        trailer: Plist.Binary.Trailer
    ) throws(Plist.Error) -> [Int] {
        guard let numObjects = Int(exactly: trailer.numObjects),
            let tableOffset = Int(exactly: trailer.offsetTableOffset)
        else {
            throw .integerOverflow
        }

        guard trailer.topObject < trailer.numObjects,
            trailer.offsetTableOffset > 8,
            trailer.numObjects.leadingZeroBitCount >= 64 - 8 * Int(trailer.objectRefSize),
            trailer.offsetTableOffset.leadingZeroBitCount >= 64 - 8 * Int(trailer.offsetIntSize)
        else {
            throw .invalidTrailer
        }

        let tableByteCount = numObjects.multipliedReportingOverflow(by: Int(trailer.offsetIntSize))
        let tableEnd = tableOffset.addingReportingOverflow(tableByteCount.partialValue)
        guard !tableByteCount.overflow, !tableEnd.overflow else {
            throw .integerOverflow
        }

        let body = bytes.dropLast(Plist.Binary.Trailer.size)
        guard tableEnd.partialValue == body.count else {
            throw .invalidTrailer
        }

        var offsets: [Int] = []
        offsets.reserveCapacity(numObjects)

        var source = Plist.Binary.Source(body.dropFirst(tableOffset))
        for _ in 0..<numObjects {
            guard let offset = Int(exactly: try source.unsigned(trailer.offsetIntSize)), offset < tableOffset else {
                throw .invalidTrailer
            }
            offsets.append(offset)
        }

        return offsets
    }
}

extension Plist.Binary.Context {
    func parseObject(at objectIndex: UInt64) throws(Plist.Error) -> (value: Plist.Value, height: Int) {

        if let cached = parsedObjects[objectIndex] {
            guard objectsInProgress.count &+ cached.height <= Plist.depth else {
                throw .invalidObjectReference(objectIndex)
            }
            return cached
        }

        guard !objectsInProgress.contains(objectIndex) else {
            throw .circularReference
        }
        guard objectIndex < offsets.count, objectsInProgress.count < Plist.depth else {
            throw .invalidObjectReference(objectIndex)
        }
        let offset = offsets[Int(objectIndex)]
        guard offset >= 8 else {
            throw .invalidObjectReference(objectIndex)
        }

        objectsInProgress.insert(objectIndex)
        defer { objectsInProgress.remove(objectIndex) }

        var source = Plist.Binary.Source(bytes.dropFirst(offset))
        let marker = try source.byte()
        let lowNibble = Plist.Binary.Marker.lowNibble(marker)

        let value: Plist.Value
        var height = 0

        switch marker {

        case Plist.Binary.Marker.null:
            value = .null

        case Plist.Binary.Marker.boolFalse:
            value = .bool(false)

        case Plist.Binary.Marker.boolTrue:
            value = .bool(true)

        case 0x10...0x13:
            value = .integer(Int128(Int64(bitPattern: try source.unsigned(1 << lowNibble))))

        case 0x14:
            value = .integer(try Self.wideInteger(&source))

        case 0x15...0x1F:
            throw .integerOverflow

        case Plist.Binary.Marker.real4:
            value = .real(Double(Float(bitPattern: UInt32(truncatingIfNeeded: try source.unsigned(4)))))

        case Plist.Binary.Marker.real8:
            value = .real(Double(bitPattern: try source.unsigned(8)))

        case Plist.Binary.Marker.date:
            value = .date(Double(bitPattern: try source.unsigned(8)))

        case 0x40...0x4F:
            value = .data([UInt8](try source.bytes(try length(lowNibble, from: &source))))

        case 0x50...0x5F:
            let units = try source.bytes(try length(lowNibble, from: &source))
            value = .string(String(decoding: units.lazy.map(UInt16.init), as: UTF16.self))

        case 0x60...0x6F:
            let count = try length(lowNibble, from: &source)
            guard count > 0 else {
                throw .unexpectedEndOfData
            }
            var units: [UInt16] = []
            units.reserveCapacity(count)
            for _ in 0..<count {
                units.append(UInt16(truncatingIfNeeded: try source.unsigned(2)))
            }
            value = .string(String(decoding: units, as: UTF16.self))

        case 0xA0...0xAF:
            let count = try length(lowNibble, from: &source)
            var elements: [Plist.Value] = []
            elements.reserveCapacity(count)
            for _ in 0..<count {
                let element = try parseObject(at: try source.unsigned(trailer.objectRefSize))
                height = max(height, element.height)
                elements.append(element.value)
            }
            value = .array(elements)

        case 0xD0...0xDF:
            let count = try length(lowNibble, from: &source)
            let keyReferences = try references(count, from: &source)
            let valueReferences = try references(count, from: &source)

            var members: [(key: String, value: Plist.Value)] = []
            members.reserveCapacity(count)
            var keys: Set<String> = []
            for (keyReference, valueReference) in zip(keyReferences, valueReferences) {
                guard case .string(let key) = try parseObject(at: keyReference).value else {
                    throw .typeMismatch(expected: "string key", got: "non-string")
                }
                let member = try parseObject(at: valueReference)
                height = max(height, member.height)
                if keys.insert(key).inserted {
                    members.append((key: key, value: member.value))
                }
            }
            value = .dictionary(members)

        default:
            throw .invalidObjectType(marker)
        }

        guard source.rest.startIndex <= trailer.offsetTableOffset else {
            throw .unexpectedEndOfData
        }

        let object = (value: value, height: height &+ 1)
        parsedObjects[objectIndex] = object
        return object
    }
}

extension Plist.Binary.Context {
    private func references(
        _ count: Int,
        from source: inout Plist.Binary.Source
    ) throws(Plist.Error) -> [UInt64] {
        var references: [UInt64] = []
        references.reserveCapacity(count)
        for _ in 0..<count {
            references.append(try source.unsigned(trailer.objectRefSize))
        }
        return references
    }

    private func length(
        _ lowNibble: UInt8,
        from source: inout Plist.Binary.Source
    ) throws(Plist.Error) -> Int {
        guard lowNibble == Plist.Binary.Marker.extendedLength else {
            return Int(lowNibble)
        }

        let sizeMarker = try source.byte()
        guard Plist.Binary.Marker.highNibble(sizeMarker) == Plist.Binary.Marker.integerType else {
            throw .invalidObjectType(sizeMarker)
        }

        let sizeCode = Plist.Binary.Marker.lowNibble(sizeMarker)
        guard sizeCode <= 3 else {
            throw .integerOverflow
        }

        let written = try source.unsigned(1 << sizeCode)
        guard written <= bytes.count, let length = Int(exactly: written) else {
            throw .unexpectedEndOfData
        }
        return length
    }

    private static func wideInteger(_ source: inout Plist.Binary.Source) throws(Plist.Error) -> Int128 {
        let high = try source.unsigned(8)
        let low = try source.unsigned(8)

        if high == 0 {
            return Int128(low)
        }

        guard high == .max, Int64(bitPattern: low) < 0 else {
            throw .integerOverflow
        }

        return Int128(Int64(bitPattern: low))
    }
}

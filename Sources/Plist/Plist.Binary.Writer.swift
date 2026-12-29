extension Plist.Binary {

    final class Writer {
        var bytes: [UInt8] = []
        var objects: [(value: Plist.Value, references: [UInt64])] = []
        var uniqueObjects: [Plist.Value: UInt64] = [:]
    }
}

extension Plist.Binary.Writer {
    func write(_ plist: Plist) {

        let root = collectObjects(plist.value)
        let referenceExponent = Self.exponent(of: UInt64(objects.count))

        bytes.append(contentsOf: Plist.Binary.magic)
        bytes.append(contentsOf: [0x30, 0x30])

        var offsets: [UInt64] = []
        offsets.reserveCapacity(objects.count)
        for object in objects {
            offsets.append(UInt64(bytes.count))
            writeObject(object.value, references: object.references, exponent: referenceExponent)
        }

        let tableOffset = UInt64(bytes.count)
        let offsetExponent = Self.exponent(of: tableOffset)
        for offset in offsets {
            writeBigEndian(offset, exponent: offsetExponent)
        }

        bytes.append(contentsOf: [0, 0, 0, 0, 0, 0, 1 << offsetExponent, 1 << referenceExponent])
        writeBigEndian(UInt64(objects.count), exponent: 3)
        writeBigEndian(root, exponent: 3)
        writeBigEndian(tableOffset, exponent: 3)
    }
}

extension Plist.Binary.Writer {
    func collectObjects(_ value: Plist.Value) -> UInt64 {
        var open: [Plist.Binary.Writer.Container] = []
        var current = value
        while true {
            var collected: UInt64?
            let isShared = Self.isShared(current)
            if isShared, let existing = uniqueObjects[current] {
                collected = existing
            } else {
                let index = UInt64(objects.count)
                objects.append((value: current, references: []))
                if isShared {
                    uniqueObjects[current] = index
                }
                switch current {
                case .array(let elements):
                    open.append(Plist.Binary.Writer.Container(index: index, elements: elements))

                case .dictionary(let members):
                    open.append(Plist.Binary.Writer.Container(index: index, members: members))

                default:
                    collected = index
                }
            }

            while true {
                if let reference = collected {
                    guard !open.isEmpty else { return reference }
                    open[open.endIndex - 1].references.append(reference)
                }
                if let child = open[open.endIndex - 1].next() {
                    current = child
                    break
                }
                let container = open.removeLast()
                objects[Int(container.index)].references = container.references
                collected = container.index
            }
        }
    }
}

extension Plist.Binary.Writer {

    static func isShared(_ value: Plist.Value) -> Bool {
        switch value {
        case .string(let text): text.utf8.count < 64
        case .data(let data): data.count < 64
        case .real(let number), .date(let number): !number.isNaN
        case .integer, .bool, .null: true
        case .array, .dictionary: false
        }
    }
}

extension Plist.Binary.Writer {
    func writeObject(_ value: Plist.Value, references: [UInt64], exponent: UInt8) {
        switch value {
        case .null:
            bytes.append(Plist.Binary.Marker.null)

        case .bool(let flag):
            bytes.append(flag ? Plist.Binary.Marker.boolTrue : Plist.Binary.Marker.boolFalse)

        case .integer(let number):
            writeInteger(number)

        case .real(let number):
            bytes.append(Plist.Binary.Marker.real8)
            writeBigEndian(number.bitPattern, exponent: 3)

        case .date(let seconds):
            bytes.append(Plist.Binary.Marker.date)
            writeBigEndian(seconds.bitPattern, exponent: 3)

        case .data(let data):
            writeMarker(Plist.Binary.Marker.dataType, length: data.count)
            bytes.append(contentsOf: data)

        case .string(let text):
            writeString(text)

        case .array(let elements):
            writeMarker(Plist.Binary.Marker.arrayType, length: elements.count)
            for element in references {
                writeBigEndian(element, exponent: exponent)
            }

        case .dictionary(let members):
            writeMarker(Plist.Binary.Marker.dictType, length: members.count)
            for (place, key) in references.enumerated() where place.isMultiple(of: 2) {
                writeBigEndian(key, exponent: exponent)
            }
            for (place, value) in references.enumerated() where !place.isMultiple(of: 2) {
                writeBigEndian(value, exponent: exponent)
            }
        }
    }
}

extension Plist.Binary.Writer {
    func writeInteger(_ value: Int128) {
        guard Int64(exactly: value) != nil else {
            bytes.append(Plist.Binary.Marker.integerType | 4)
            writeBigEndian(UInt64(truncatingIfNeeded: value >> 64), exponent: 3)
            writeBigEndian(UInt64(truncatingIfNeeded: value), exponent: 3)
            return
        }

        let unsigned = UInt64(truncatingIfNeeded: value)
        let exponent = Self.exponent(of: unsigned)
        bytes.append(Plist.Binary.Marker.integerType | exponent)
        writeBigEndian(unsigned, exponent: exponent)
    }

    func writeString(_ text: String) {

        let isASCII = text.utf8.allSatisfy { $0 < 128 }

        if isASCII {
            writeMarker(Plist.Binary.Marker.asciiType, length: text.utf8.count)
            bytes.append(contentsOf: text.utf8)
        } else {

            let utf16 = Array(text.utf16)
            writeMarker(Plist.Binary.Marker.unicodeType, length: utf16.count)
            for codeUnit in utf16 {
                bytes.append(UInt8(codeUnit >> 8))
                bytes.append(UInt8(codeUnit & 0xFF))
            }
        }
    }

    func writeMarker(_ marker: UInt8, length: Int) {
        if length < 15 {
            bytes.append(marker | UInt8(length))
        } else {
            bytes.append(marker | Plist.Binary.Marker.extendedLength)
            writeInteger(Int128(length))
        }
    }

    func writeBigEndian(_ value: UInt64, exponent: UInt8) {
        let bitCount = 8 << exponent
        for shift in stride(from: 56, through: 0, by: -8) where shift < bitCount {
            bytes.append(UInt8(truncatingIfNeeded: value >> shift))
        }
    }

    static func exponent(of value: UInt64) -> UInt8 {
        let significant = 64 - value.leadingZeroBitCount
        return (significant > 8 ? 1 : 0) + (significant > 16 ? 1 : 0) + (significant > 32 ? 1 : 0)
    }
}

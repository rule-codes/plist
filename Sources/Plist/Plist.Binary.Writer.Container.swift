extension Plist.Binary.Writer {

    struct Container {
        let index: UInt64
        var references: [UInt64] = []
        private let elements: [Plist.Value]
        private let members: [(key: String, value: Plist.Value)]
        private var position = 0

        init(index: UInt64, elements: [Plist.Value]) {
            self.index = index
            self.elements = elements
            self.members = []
            references.reserveCapacity(elements.count)
        }

        init(index: UInt64, members: [(key: String, value: Plist.Value)]) {
            self.index = index
            self.elements = []
            self.members = members
            references.reserveCapacity(members.count * 2)
        }
    }
}

extension Plist.Binary.Writer.Container {
    mutating func next() -> Plist.Value? {
        guard position < elements.count + members.count * 2 else { return nil }
        defer { position += 1 }
        guard !members.isEmpty else { return elements[position] }
        let member = members[position / 2]
        return position.isMultiple(of: 2) ? .string(member.key) : member.value
    }
}

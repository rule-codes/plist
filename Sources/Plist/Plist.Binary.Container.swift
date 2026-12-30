extension Plist.Binary {

    struct Container {
        let offset: Int
        let weightBefore: Int
        let isDictionary: Bool

        private var names: Plist.Binary.Source
        private(set) var values: Plist.Binary.Source
        private var remaining = 0
        private var height = 0
        private var elements: [Plist.Value] = []
        private var members: [(key: String, value: Plist.Value)] = []
        private var keys: Set<Plist.Spelling> = []
        private var key: String?

        init(array values: Plist.Binary.Source, count: Int, offset: Int, weightBefore: Int) {
            self.remaining = count
            self.offset = offset
            self.weightBefore = weightBefore
            self.isDictionary = false
            self.names = Plist.Binary.Source([])
            self.values = values
        }

        init(dictionary names: Plist.Binary.Source, values: Plist.Binary.Source, offset: Int, weightBefore: Int) {
            self.offset = offset
            self.weightBefore = weightBefore
            self.isDictionary = true
            self.names = names
            self.values = values
        }
    }
}

extension Plist.Binary.Container {
    mutating func reference(of size: UInt8) throws(Plist.Error) -> UInt64? {
        if isDictionary, key == nil {
            return names.rest.isEmpty ? nil : try names.unsigned(size)
        }
        if isDictionary {
            return values.rest.isEmpty ? nil : try values.unsigned(size)
        }
        guard remaining > 0 else { return nil }
        remaining -= 1
        return try values.unsigned(size)
    }

    mutating func take(_ object: Plist.Binary.Object) throws(Plist.Error) {
        guard isDictionary else {
            height = max(height, object.height)
            elements.append(object.value)
            return
        }
        guard let name = key else {
            guard case .string(let name) = object.value else {
                throw .typeMismatch(expected: "string key", got: "non-string")
            }
            key = name
            return
        }
        key = nil
        height = max(height, object.height)
        if keys.insert(Plist.Spelling(name)).inserted {
            members.append((key: name, value: object.value))
        }
    }

    func object(weight: Int) -> Plist.Binary.Object {
        Plist.Binary.Object(
            value: isDictionary ? .dictionary(members) : .array(elements),
            height: height &+ 1,
            weight: weight
        )
    }
}

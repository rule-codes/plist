extension Plist {

    struct Members {
        private(set) var list: [(key: Swift.String, value: Plist.Value)] = []
        private var places: [Plist.Spelling: Int] = [:]
    }
}

extension Plist.Members {
    mutating func set(_ key: Swift.String, _ value: Plist.Value) {
        let spelling = Plist.Spelling(key)
        if let place = places[spelling] {
            list[place].value = value
        } else {
            places[spelling] = list.count
            list.append((key: key, value: value))
        }
    }
}

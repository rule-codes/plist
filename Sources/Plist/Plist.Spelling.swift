extension Plist {

    struct Spelling {
        let text: Swift.String

        init(_ text: Swift.String) {
            self.text = text
        }
    }
}

extension Plist.Spelling: Swift.Hashable {
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.text.utf8.elementsEqual(rhs.text.utf8)
    }

    func hash(into hasher: inout Hasher) {
        var text = text
        text.withUTF8 { unsafe hasher.combine(bytes: UnsafeRawBufferPointer($0)) }
    }
}

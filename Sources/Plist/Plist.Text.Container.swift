extension Plist.Text {

    struct Container {
        let isDictionary: Bool
        let isBraced: Bool
        var elements: [Plist.Value] = []
        var members = Plist.Members()
        var key: Swift.String = ""

        init(array: Void) {
            isDictionary = false
            isBraced = true
        }

        init(dictionary: Void) {
            isDictionary = true
            isBraced = true
        }

        init(entriesWithoutBraces: Void) {
            isDictionary = true
            isBraced = false
        }
    }
}

extension Plist.Text.Container {
    var value: Plist.Value {
        isDictionary ? .dictionary(members.list) : .array(elements)
    }
}

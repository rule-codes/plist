extension Plist.XML {

    /// How written XML is laid out: on one line, or indented with one element per line.
    public enum Layout: Sendable, Hashable {

        case compact

        case indented
    }
}

extension Plist.ND {

    /// The lines read so far from one source; the actor serialises every call to `next()`.
    @usableFromInline
    internal actor State {

        /// The next byte of the source, nil at its end, or the failure it threw.
        let pull: () async -> Result<UInt8?, Plist.Error>

        var buffer: [UInt8] = []

        var done = false

        @usableFromInline
        init(_ pull: sending @escaping () async -> Result<UInt8?, Plist.Error>) {
            self.pull = pull
        }
    }
}

extension Plist.ND.State {

    @usableFromInline
    func next() async -> Result<Plist, Plist.Error>? {
        if done { return nil }

        while true {
            let byte: UInt8?
            switch await pull() {
            case .success(let next):
                byte = next

            case .failure(let failure):
                // swift-linter:disable:next state split across await
                // REASON: `done` only goes from false to true; a source failure ends the stream whatever another call did meanwhile.
                done = true
                buffer.removeAll()
                return .failure(failure)
            }

            guard let byte else {

                done = true
                if buffer.isEmpty { return nil }
                defer { buffer.removeAll() }
                return parseLine()
            }

            if byte == 0x0A {
                if buffer.isEmpty { continue }
                defer { buffer.removeAll(keepingCapacity: true) }
                return parseLine()
            }

            if byte == 0x0D { continue }

            buffer.append(byte)
        }
    }

    func parseLine() -> Result<Plist, Plist.Error> {

        if buffer.count >= 6,
            buffer[0] == 0x62,
            buffer[1] == 0x70,
            buffer[2] == 0x6C,
            buffer[3] == 0x69,
            buffer[4] == 0x73,
            buffer[5] == 0x74
        {
            return .failure(.unknownFormat)
        }

        do throws(Plist.Error) {
            let plist = try Plist.parse.xml(buffer)
            return .success(plist)
        } catch {
            return .failure(error)
        }
    }
}

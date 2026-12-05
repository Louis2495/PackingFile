import Foundation

// Stored entries keep the backup readable by ordinary ZIP tools and bound extraction memory.
enum StoredZIP {
    static let maximumSize = 256 * 1024 * 1024
    private static let local: UInt32 = 0x04034b50
    private static let directory: UInt32 = 0x02014b50
    private static let end: UInt32 = 0x06054b50
    private static let crcTable: [UInt32] = (0..<256).map { input in
        var value = UInt32(input)
        for _ in 0..<8 { value = value & 1 == 1 ? (value >> 1) ^ 0xedb88320 : value >> 1 }
        return value
    }

    private static func crc(_ data: Data) -> UInt32 {
        ~data.reduce(UInt32.max) { crcTable[Int(($0 ^ UInt32($1)) & 255)] ^ ($0 >> 8) }
    }

    static func encode(_ files: [String: Data]) throws -> Data {
        guard files.count < Int(UInt16.max), files.values.reduce(0, { $0 + $1.count }) <= maximumSize else { throw TravelError.invalidArchive }
        var body = Data()
        var index = Data()
        for (name, data) in files.sorted(by: { $0.key < $1.key }) {
            let label = Data(name.utf8)
            guard label.count <= Int(UInt16.max) else { throw TravelError.invalidArchive }
            let offset = UInt32(body.count)
            let checksum = crc(data)
            let size = UInt32(data.count)
            var metadata = Data()
            metadata.put(UInt16(20)); metadata.put(UInt16(0x0800)); metadata.put(UInt16(0))
            metadata.put(UInt16(0)); metadata.put(UInt16(33))
            metadata.put(checksum); metadata.put(size); metadata.put(size)
            metadata.put(UInt16(label.count)); metadata.put(UInt16(0))
            body.put(local); body.append(metadata); body.append(label); body.append(data)
            index.put(directory); index.put(UInt16(20)); index.append(metadata)
            index.put(UInt16(0)); index.put(UInt16(0)); index.put(UInt16(0)); index.put(UInt32(0)); index.put(offset)
            index.append(label)
        }
        let offset = UInt32(body.count)
        body.append(index)
        body.put(end); body.put(UInt16(0)); body.put(UInt16(0))
        body.put(UInt16(files.count)); body.put(UInt16(files.count))
        body.put(UInt32(index.count)); body.put(offset); body.put(UInt16(0))
        guard body.count <= maximumSize else { throw TravelError.invalidArchive }
        return body
    }

    static func decode(_ archive: Data) throws -> [String: Data] {
        guard (22...maximumSize).contains(archive.count) else { throw TravelError.invalidArchive }
        let footer = archive.count - 22
        guard archive.word(footer, 4) == end, archive.word(footer + 4, 4) == 0,
              archive.word(footer + 8, 2) == archive.word(footer + 10, 2),
              archive.word(footer + 20, 2) == 0 else { throw TravelError.invalidArchive }
        let indexOffset = Int(archive.word(footer + 16, 4))
        guard indexOffset + Int(archive.word(footer + 12, 4)) == footer else { throw TravelError.invalidArchive }
        var offset = 0
        var index = indexOffset
        var files: [String: Data] = [:]
        for _ in 0..<Int(archive.word(footer + 10, 2)) {
            guard offset + 30 <= indexOffset, index + 46 <= footer, archive.word(offset, 4) == local,
                  archive.word(index, 4) == directory, archive.word(index + 42, 4) == UInt32(offset),
                  archive.word(offset + 6, 2) == 0x0800, archive.word(offset + 8, 2) == 0,
                  archive.word(offset + 28, 2) == 0, archive.word(index + 30, 4) == 0,
                  archive[(offset + 4)..<(offset + 30)].elementsEqual(archive[(index + 6)..<(index + 32)]) else { throw TravelError.invalidArchive }
            let size = Int(archive.word(offset + 18, 4))
            let length = Int(archive.word(offset + 26, 2))
            let payload = offset + 30 + length
            guard size == Int(archive.word(offset + 22, 4)), payload + size <= indexOffset,
                  index + 46 + length <= footer,
                  archive[(offset + 30)..<payload].elementsEqual(archive[(index + 46)..<(index + 46 + length)]),
                  let name = String(data: archive.subdata(in: (offset + 30)..<payload), encoding: .utf8),
                  files[name] == nil else { throw TravelError.invalidArchive }
            let data = archive.subdata(in: payload..<(payload + size))
            guard crc(data) == archive.word(offset + 14, 4) else { throw TravelError.invalidArchive }
            files[name] = data
            offset = payload + size
            index += 46 + length
        }
        guard offset == indexOffset, index == footer else { throw TravelError.invalidArchive }
        return files
    }
}

private extension Data {
    mutating func put<T: FixedWidthInteger>(_ value: T) {
        var littleEndian = value.littleEndian
        Swift.withUnsafeBytes(of: &littleEndian) { append(contentsOf: $0) }
    }

    func word(_ offset: Int, _ size: Int) -> UInt32 {
        (0..<size).reduce(0) { $0 | (UInt32(self[offset + $1]) << ($1 * 8)) }
    }
}

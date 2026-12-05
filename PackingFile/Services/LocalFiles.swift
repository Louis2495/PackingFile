import Foundation
import UIKit

enum LocalFiles {
    static func root() throws -> URL {
        let folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("PackingFileMedia", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    static func url(_ filename: String) throws -> URL {
        guard !filename.isEmpty, filename != ".", filename != "..", !filename.contains("/"), !filename.contains("\\"), !filename.contains(":") else { throw TravelError.invalidArchive }
        return try root().appendingPathComponent(filename)
    }

    static func save(_ bytes: Data, extension suffix: String) throws -> String {
        let cleaned = suffix.filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        let filename = UUID().uuidString + (cleaned.isEmpty ? "" : "." + cleaned)
        try bytes.write(to: url(filename), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        return filename
    }

    static func remove(_ name: String) throws { try FileManager.default.removeItem(at: url(name)) }

    static let maximumAttachmentSize = 50 * 1024 * 1024

    static func importFile(_ source: URL) throws -> String {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let values = try source.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true, let size = values.fileSize, size <= maximumAttachmentSize else {
            throw CocoaError(.fileReadTooLarge)
        }
        let data = try Data(contentsOf: source, options: .mappedIfSafe)
        guard data.count <= maximumAttachmentSize else { throw CocoaError(.fileReadTooLarge) }
        return try save(data, extension: source.pathExtension)
    }

    static func export(_ data: Data, name: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let leaf = (name as NSString).lastPathComponent
        guard !leaf.isEmpty, leaf != ".", leaf != "..", !leaf.contains("\\") else { throw TravelError.invalidArchive }
        let target = folder.appendingPathComponent(leaf)
        try data.write(to: target, options: .atomic)
        return target
    }

    static func csv(_ trip: Trip) throws -> URL {
        func quote(_ field: String) -> String {
            let safe = field.first.map { "=+-@\t\r".contains($0) } == true ? "'" + field : field
            return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        let rows = trip.items.map { [$0.name, $0.category, String($0.quantity), String($0.packed), $0.notes].map(quote).joined(separator: ",") }
        return try export(Data((["Item,Category,Quantity,Packed,Notes"] + rows).joined(separator: "\r\n").utf8), name: "Packing List.csv")
    }

    @MainActor
    static func pdf(_ trip: Trip) throws -> URL {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let service = UIGraphicsPDFRenderer(bounds: page)
        let data = service.pdfData { context in
            let rows = trip.items.map { "\($0.packed)/\($0.quantity)   \($0.name)  ·  \($0.category)" }
            let rowCount = max(1, rows.count)
            for start in stride(from: 0, to: rowCount, by: 34) {
                context.beginPage()
                (trip.name as NSString).draw(in: CGRect(x: 40, y: 34, width: 532, height: 34), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 23), .foregroundColor: UIColor.black])
                for (offset, row) in rows.dropFirst(start).prefix(34).enumerated() {
                    (row as NSString).draw(in: CGRect(x: 40, y: 78 + 20 * offset, width: 532, height: 20), withAttributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.black])
                }
            }
        }
        return try export(data, name: "Packing List.pdf")
    }
}

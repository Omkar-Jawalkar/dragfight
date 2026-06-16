import AppKit
import ApplicationServices
import UniformTypeIdentifiers

enum DragContentInspector {
    /// Returns true only when the system drag pasteboard contains file/folder paths
    /// from a new drag (pasteboard changeCount differs from mouse-down baseline).
    static func isFileOrFolderDrag(sincePasteboardChangeCount baseline: Int) -> Bool {
        let pasteboard = NSPasteboard(name: .drag)
        guard pasteboard.changeCount != baseline else { return false }
        return !draggedFilePaths(from: pasteboard).isEmpty
    }

    static func guessTargetType(at location: CGPoint) -> DragTargetType {
        let paths = draggedFilePaths()
        if !paths.isEmpty {
            return targetType(forPath: paths[0])
        }
        if let axPath = accessibilityFilePath(at: location) {
            return targetType(forPath: axPath)
        }
        return .file
    }

    static func draggedFilePaths(from pasteboard: NSPasteboard = NSPasteboard(name: .drag)) -> [String] {
        var paths: [String] = []

        if let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] {
            paths.append(contentsOf: urls.map(\.path))
        }

        let legacyFilenames = NSPasteboard.PasteboardType("NSFilenamesPboardType")
        if let filenames = pasteboard.propertyList(forType: legacyFilenames) as? [String] {
            paths.append(contentsOf: filenames)
        }

        let fileTypes: [NSPasteboard.PasteboardType] = [
            .fileURL,
            NSPasteboard.PasteboardType("public.file-url")
        ]
        for type in fileTypes {
            guard pasteboard.availableType(from: [type]) != nil,
                  let items = pasteboard.pasteboardItems else { continue }
            for item in items {
                if let urlString = item.string(forType: type),
                   let url = URL(string: urlString),
                   url.isFileURL {
                    paths.append(url.path)
                }
            }
        }

        return Array(Set(paths.filter { !$0.isEmpty && fileExists(at: $0) }))
    }

    private static func targetType(forPath path: String) -> DragTargetType {
        var isDirectory: ObjCBool = false
        FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
        if isDirectory.boolValue { return .file }

        let ext = (path as NSString).pathExtension.lowercased()
        let imageExtensions = ["png", "jpg", "jpeg", "gif", "webp", "heic", "tiff", "bmp"]
        if imageExtensions.contains(ext) { return .image }
        return .file
    }

    private static func fileExists(at path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }

    private static func accessibilityFilePath(at location: CGPoint) -> String? {
        guard AXIsProcessTrusted() else { return nil }

        let systemWide = AXUIElementCreateSystemWide()
        var element: AXUIElement?
        let result = AXUIElementCopyElementAtPosition(
            systemWide,
            Float(location.x),
            Float(location.y),
            &element
        )
        guard result == .success, let element else { return nil }

        if let filename = copyAttribute(element, kAXFilenameAttribute as String), !filename.isEmpty {
            return filename
        }
        return nil
    }

    private static func copyAttribute(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard status == .success, let value else { return nil }
        return value as? String
    }
}

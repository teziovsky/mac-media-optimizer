import Darwin
import Foundation
import ImageIO

enum FileDatePreservation {
    /// Copies the source file's creation (birth) and modification dates onto the destination file.
    static func copyDates(from sourceURL: URL, to destinationURL: URL) throws {
        let values = try sourceURL.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey])
        let created = values.creationDate ?? values.contentModificationDate ?? Date()
        let modified = values.contentModificationDate ?? created
        try applyFileDates(to: destinationURL, created: created, modified: modified)
    }

    private static func applyFileDates(to url: URL, created: Date, modified: Date) throws {
        try setAPFSBirthAndModificationTimes(url: url, created: created, modified: modified)

        var resourceValues = URLResourceValues()
        resourceValues.creationDate = created
        resourceValues.contentModificationDate = modified
        var mutableURL = url
        try mutableURL.setResourceValues(resourceValues)

        try FileManager.default.setAttributes(
            [
                .creationDate: created,
                .modificationDate: modified,
            ],
            ofItemAtPath: url.path
        )
    }

    private static func setAPFSBirthAndModificationTimes(
        url: URL,
        created: Date,
        modified: Date
    ) throws {
        var crtime = makeTimespec(from: created)
        var modtime = makeTimespec(from: modified)
        var attributeList = attrlist()
        attributeList.bitmapcount = UInt16(ATTR_BIT_MAP_COUNT)
        attributeList.commonattr = attrgroup_t(UInt32(ATTR_CMN_CRTIME | ATTR_CMN_MODTIME))

        try url.path.withCString { path in
            let status = withUnsafeMutablePointer(to: &attributeList) { listPointer in
                withUnsafeMutablePointer(to: &crtime) { createdPointer in
                    withUnsafeMutablePointer(to: &modtime) { modifiedPointer in
                        var buffer = (createdPointer.pointee, modifiedPointer.pointee)
                        return withUnsafeMutablePointer(to: &buffer) { bufferPointer in
                            setattrlist(
                                path,
                                UnsafeMutableRawPointer(listPointer).assumingMemoryBound(to: attrlist.self),
                                UnsafeMutableRawPointer(bufferPointer),
                                MemoryLayout<timespec>.size * 2,
                                0
                            )
                        }
                    }
                }
            }
            if status != 0 {
                throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EINVAL)
            }
        }
    }

    private static func makeTimespec(from date: Date) -> timespec {
        let seconds = date.timeIntervalSince1970
        var spec = timespec()
        spec.tv_sec = __darwin_time_t(seconds.rounded(.down))
        let fraction = seconds - Double(spec.tv_sec)
        spec.tv_nsec = Int((fraction * 1_000_000_000).rounded())
        return spec
    }
}

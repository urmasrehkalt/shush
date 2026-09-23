import Foundation
import Testing

struct BundleMetadataTests {
    @Test func applicationUsesShushName() throws {
        let plistURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/Info.plist")
        let data = try Data(contentsOf: plistURL)
        let info = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]

        #expect(info?["CFBundleName"] as? String == "Shush!")
        #expect(info?["CFBundleDisplayName"] as? String == "Shush!")
    }
}

import Foundation

@main
struct ProjectConfigSmokeTest {
    static func main() throws {
        let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let project = root.appendingPathComponent("SkillDouDiZhu.xcodeproj/project.pbxproj")
        let scheme = root.appendingPathComponent("SkillDouDiZhu.xcodeproj/xcshareddata/xcschemes/SkillDouDiZhu.xcscheme")
        let text = try String(contentsOf: project, encoding: .utf8)

        assert(text.contains("TARGETED_DEVICE_FAMILY = 1;"), "App should target iPhone only")
        assert(text.contains("SUPPORTED_PLATFORMS = \"iphoneos iphonesimulator\";"), "App should support device and simulator builds")
        assert(text.contains("INFOPLIST_KEY_UIRequiresFullScreen = YES;"), "App should require full screen")
        assert(text.contains("INFOPLIST_KEY_UIStatusBarHidden = YES;"), "App should hide status bar")
        assert(text.contains("INFOPLIST_KEY_UIViewControllerBasedStatusBarAppearance = NO;"), "Status bar hiding should be Info.plist controlled")
        assert(text.contains("INFOPLIST_KEY_UISupportedInterfaceOrientations = \"UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight\";"), "App should be landscape-only on iPhone")
        assert(FileManager.default.fileExists(atPath: scheme.path), "Shared Xcode scheme should exist")

        print("Project config smoke test passed")
    }
}

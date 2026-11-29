"""One-time migration of the legacy CocoaPods project to pinned Swift packages."""
from pathlib import Path
import re
p = Path(__file__).resolve().parents[1] / "CastIt.xcodeproj/project.pbxproj"
s = p.read_text()
# Remove generated CocoaPods object definitions and their references.
ids = ["5E84F27D0FD784038CE586C7","F5BD59CE718C20FEE9EF0078","86ED7E76FFA4DD19C6B4C755","F8FB7A9BAC2B70F7C7B81A19","C9AFCC817CA7E0E9A122F2AA","7B4BB4D516D1A445885479CC","7D3EA9E468328CA812958AD6"]
for oid in ids:
    s = re.sub(r"\t\t" + oid + r" /\*[^\n]*?\*/ = \{\n.*?\n\t\t\};\n", "", s, flags=re.S)
    s = re.sub(r"^.*" + oid + r".*\n", "", s, flags=re.M)
s = s.replace("IPHONEOS_DEPLOYMENT_TARGET = 14.6;", "IPHONEOS_DEPLOYMENT_TARGET = 15.0;")
s = s.replace("import Firebase", "import FirebaseCore")
# The unused recovered reference points outside this checkout. Keep the bundled font reference.
s = re.sub(r"^.*B2F830C527C3D2B800826E79.*\n", "", s, flags=re.M)
packages = [
    ("A10000000000000000000001", "https://github.com/firebase/firebase-ios-sdk.git", "13.2.0"),
    ("A10000000000000000000002", "https://github.com/googleads/swift-package-manager-google-mobile-ads.git", "13.13.0"),
    ("A10000000000000000000003", "https://github.com/googleads/swift-package-manager-google-user-messaging-platform.git", "3.1.0"),
]
products = [
    ("A20000000000000000000001","A30000000000000000000001",packages[0][0],"FirebaseAnalytics"),
    ("A20000000000000000000002","A30000000000000000000002",packages[0][0],"FirebaseCrashlytics"),
    ("A20000000000000000000003","A30000000000000000000003",packages[1][0],"GoogleMobileAds"),
    ("A20000000000000000000004","A30000000000000000000004",packages[2][0],"GoogleUserMessagingPlatform"),
]
s = s.replace("/* Begin PBXBuildFile section */", "/* Begin PBXBuildFile section */\n" + "\n".join(
    f"\t\t{bid} /* {name} in Frameworks */ = {{isa = PBXBuildFile; productRef = {pid}; }};" for pid,bid,_,name in products))
anchor = "B27981BA27A888B500E21C5B /* Frameworks */ = {"
start = s.index(anchor)
i = s.index("files = (", start) + len("files = (")
s = s[:i] + "\n" + "\n".join(f"\t\t\t\t{bid} /* {name} in Frameworks */," for _,bid,_,name in products) + s[i:]
s = s.replace("\t\t\tproductName = CastIt;", "\t\t\tpackageProductDependencies = (\n" + "\n".join(f"\t\t\t\t{pid}," for pid,_,_,_ in products) + "\n\t\t\t);\n\t\t\tproductName = CastIt;")
s = s.replace('\t\t\tprojectDirPath = "";', '\t\t\tpackageReferences = (\n' + "\n".join(f"\t\t\t\t{pid}," for pid,_,_ in packages) + '\n\t\t\t);\n\t\t\tprojectDirPath = "";')
sections = "\n/* Begin XCRemoteSwiftPackageReference section */\n" + "\n".join(
    f'\t\t{pid} = {{isa = XCRemoteSwiftPackageReference; repositoryURL = "{url}"; requirement = {{kind = exactVersion; version = {v}; }}; }};' for pid,url,v in packages)
sections += "\n/* End XCRemoteSwiftPackageReference section */\n/* Begin XCSwiftPackageProductDependency section */\n" + "\n".join(
    f"\t\t{pid} = {{isa = XCSwiftPackageProductDependency; package = {package}; productName = {name}; }};" for pid,_,package,name in products)
sections += "\n/* End XCSwiftPackageProductDependency section */\n"
s = s.replace("\n/* Begin XCBuildConfiguration section */", sections + "\n/* Begin XCBuildConfiguration section */")
# Run symbol upload only for signed device archives; local checks must not upload.
s = s.replace('"$(SRCROOT)/$(BUILT_PRODUCTS_DIR)/$(INFOPLIST_PATH)"', '"$(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/GoogleService-Info.plist"')
old = 'shellScript = "\\"\${PODS_ROOT}/FirebaseCrashlytics/run\\"\\n";'
# Match the build phase's shellScript line directly to avoid shell quoting.
s = re.sub(r'shellScript = ".*FirebaseCrashlytics/run.*?";',
           lambda _: 'shellScript = "if [ \\"$ACTION\\" = install ] && [ \\"$CODE_SIGNING_ALLOWED\\" != NO ]; then\\n  \\"\${BUILD_DIR%/Build/*}/SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/run\\"\\nfi\\n";', s)
s = s.replace('\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;', '\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;\n\t\t\t\tOTHER_LDFLAGS = "$(inherited) -ObjC";')
s = s.replace('\t\t\t\tINFOPLIST_KEY_UIRequiredDeviceCapabilities = gamekit;\n', '')
p.write_text(s)

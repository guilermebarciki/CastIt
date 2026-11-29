from pathlib import Path
root = Path(__file__).resolve().parents[1]
p = root / "CastIt.xcodeproj/project.pbxproj"
s = p.read_text()
def add(section, body):
 global s
 s = s.replace("/* End " + section + " section */", body + "\n/* End " + section + " section */")
add("PBXBuildFile", "\t\tD10000000000000000000001 = {isa = PBXBuildFile; fileRef = D10000000000000000000002; };")
add("PBXFileReference", '''\t\tD10000000000000000000002 = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = CastItTests/RecoveryTests.swift; sourceTree = SOURCE_ROOT; };
\t\tD10000000000000000000003 = {isa = PBXFileReference; explicitFileType = wrapper.cfbundle; path = CastItTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };''')
add("PBXSourcesBuildPhase", "\t\tD10000000000000000000004 = {isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = (D10000000000000000000001,); runOnlyForDeploymentPostprocessing = 0; };")
add("PBXFrameworksBuildPhase", "\t\tD10000000000000000000005 = {isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };")
add("PBXResourcesBuildPhase", "\t\tD10000000000000000000006 = {isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };")
add("PBXNativeTarget", '''\t\tD10000000000000000000007 = {
 isa = PBXNativeTarget;
 buildConfigurationList = D10000000000000000000008;
 buildPhases = (D10000000000000000000004,D10000000000000000000005,D10000000000000000000006,);
 buildRules = (); dependencies = (D1000000000000000000000C,);
 name = CastItTests; productName = CastItTests;
 productReference = D10000000000000000000003;
 productType = "com.apple.product-type.bundle.unit-test";
};''')
add("XCConfigurationList", "\t\tD10000000000000000000008 = {isa = XCConfigurationList; buildConfigurations = (D10000000000000000000009,D1000000000000000000000A,); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; };")
for oid,name in [("D10000000000000000000009","Debug"),("D1000000000000000000000A","Release")]:
 add("XCBuildConfiguration", f'''\t\t{oid} = {{isa = XCBuildConfiguration; buildSettings = {{
 BUNDLE_LOADER = "$(TEST_HOST)"; TEST_HOST = "$(BUILT_PRODUCTS_DIR)/CastIt.app/CastIt";
 GENERATE_INFOPLIST_FILE = YES; IPHONEOS_DEPLOYMENT_TARGET = 15.0;
 PRODUCT_BUNDLE_IDENTIFIER = "br.com.guilermebarciki.Cast-It.Tests";
 PRODUCT_NAME = "$(TARGET_NAME)"; SDKROOT = iphoneos; SWIFT_VERSION = 5.0;
 TARGETED_DEVICE_FAMILY = "1,2"; CODE_SIGN_STYLE = Automatic;
 LD_RUNPATH_SEARCH_PATHS = ("$(inherited)", "@executable_path/Frameworks", "@loader_path/Frameworks",);
 }}; name = {name}; }};''')
sections = '''/* Begin PBXContainerItemProxy section */
D1000000000000000000000B = {isa = PBXContainerItemProxy; containerPortal = B27981B527A888B500E21C5B; proxyType = 1; remoteGlobalIDString = B27981BC27A888B500E21C5B; remoteInfo = CastIt; };
/* End PBXContainerItemProxy section */
/* Begin PBXTargetDependency section */
D1000000000000000000000C = {isa = PBXTargetDependency; target = B27981BC27A888B500E21C5B; targetProxy = D1000000000000000000000B; };
/* End PBXTargetDependency section */
'''
s = s.replace("/* Begin XCBuildConfiguration section */", sections + "\n/* Begin XCBuildConfiguration section */")
s = s.replace("targets = (\n", "targets = (\n\t\t\t\tD10000000000000000000007,\n")
s = s.replace("B27981BF27A888B500E21C5B /* CastIt */,", "B27981BF27A888B500E21C5B /* CastIt */,\n\t\t\t\tD10000000000000000000002,")
s = s.replace("B27981BD27A888B500E21C5B /* CastIt.app */,", "B27981BD27A888B500E21C5B /* CastIt.app */,\n\t\t\t\tD10000000000000000000003,")
p.write_text(s)
scheme = root / "CastIt.xcodeproj/xcshareddata/xcschemes/CastIt.xcscheme"
scheme.parent.mkdir(parents=True, exist_ok=True)
app = '<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="B27981BC27A888B500E21C5B" BuildableName="CastIt.app" BlueprintName="CastIt" ReferencedContainer="container:CastIt.xcodeproj"/>'
test = '<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="D10000000000000000000007" BuildableName="CastItTests.xctest" BlueprintName="CastItTests" ReferencedContainer="container:CastIt.xcodeproj"/>'
scheme.write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2620" version="1.3">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>
<BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{app}</BuildActionEntry>
</BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
<Testables><TestableReference skipped="NO" parallelizable="NO">{test}</TestableReference></Testables>
</TestAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/>
<ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''')

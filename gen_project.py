#!/usr/bin/env python3
"""Generate a minimal Xcode project.pbxproj for YT TV Downloader."""

import uuid

def u():
    return str(uuid.uuid4()).upper()

# --- Fixed references ---
PROJECT_NAME = "YT TV Downloader"
PRODUCT_NAME = "YT_TV_Downloader"
ORGANIZATION_NAME = "YT TV Downloader"
BUNDLE_ID = "com.yttvdownloader.app"

# Source files (relative to project dir)
SOURCE_FILES = [
    "Sources/YT_TV_Downloader/App.swift",
    "Sources/YT_TV_Downloader/Views/ContentView.swift",
    "Sources/YT_TV_Downloader/DownloadManager.swift",
    "Sources/YT_TV_Downloader/YTDLPParser.swift",
    "Sources/YT_TV_Downloader/Models.swift",
]
RESOURCE_FILES = ["Info.plist"]

FRAMEWORKS = [
    ("SwiftUI", "SwiftUI.framework"),
    ("Foundation", "Foundation.framework"),
]

# Generate UUIDs
ids = {name: u() for name in [
    "project", "main_group", "sources_group", "products_group",
    "target", "build_config_list",
    "config_debug", "config_release",
    "build_phase_sources", "build_phase_resources", "build_phase_frameworks",
] + [f"file_{i}" for i in range(len(SOURCE_FILES) + len(RESOURCE_FILES))]
+ [f"bframework_{i}" for i in range(len(FRAMEWORKS))]}

def ref(name):
    return ids[name]

lines = []
lines.append("// !$*UTF8*$!")
lines.append("{")
lines.append("	archiveVersion = 1;")
lines.append("	classes = {;")
lines.append("	};")
lines.append("	objectVersion = 52;")
lines.append("")
lines.append("	objects = {")

# --- PBXBuildFile for sources ---
for i, src in enumerate(SOURCE_FILES):
    fid = ref(f"file_{i}")
    lines.append(f"\t\t{fid} /* {src} in Sources */ = {{isa = PBXBuildFile; fileRef = {fid} /* {src} */; }};")
# PBXBuildFile for resources
for i, res in enumerate(RESOURCE_FILES):
    fid = ref(f"file_{len(SOURCE_FILES) + i}")
    lines.append(f"\t\t{fid} /* {res} in Resources */ = {{isa = PBXBuildFile; fileRef = {fid} /* {res} */; }};")

# --- PBXBuildFile for frameworks ---
for i, (name, _) in enumerate(FRAMEWORKS):
    fid = ref(f"bframework_{i}")
    lines.append(f"\t\t{fid} /* {name} in Frameworks */ = {{isa = PBXBuildFile; fileRef = {fid} /* {name} */; }};")

lines.append("")

# --- PBXFileReference for sources ---
for i, src in enumerate(SOURCE_FILES):
    fid = ref(f"file_{i}")
    # last path component as name
    name = src.split("/")[-1]
    lines.append(f"\t\t{fid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {src}; sourceTree = SOURCE_ROOT; }};")
# PBXFileReference for resources
for i, res in enumerate(RESOURCE_FILES):
    fid = ref(f"file_{len(SOURCE_FILES) + i}")
    name = res.split("/")[-1]
    lines.append(f"\t\t{fid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = {res}; sourceTree = SOURCE_ROOT; }};")
# PBXFileReference for product
product_fid = ref("products_group")  # placeholder, will use product ref below
product_ref = u()
lines.append(f"\t\t{product_ref} /* {PRODUCT_NAME}.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = {PRODUCT_NAME}.app; sourceTree = BUILT_PRODUCTS_DIR; }};")

lines.append("")

# --- PBXFileReference for frameworks ---
framework_refs = []
for i, (name, path) in enumerate(FRAMEWORKS):
    fid = ref(f"bframework_{i}")
    framework_refs.append(fid)
    lines.append(f"\t\t{fid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = wrapper.framework; name = {name}; path = {path}; sourceTree = SDKROOT; }};")

lines.append("")

# --- PBXGroup ---
# Main group children: sources_group, products_group, Info.plist file ref
main_children = [ref("sources_group"), ref("products_group")]
# sources group children
source_file_refs = [ref(f"file_{i}") for i in range(len(SOURCE_FILES))]
# resources group is under main directly (Info.plist)
resource_file_refs = [ref(f"file_{len(SOURCE_FILES) + i}") for i in range(len(RESOURCE_FILES))]

lines.append(f"\t\t{ref('main_group')} /* YT TV Downloader */ = {{")
lines.append("\t\t\tisa = PBXGroup;")
lines.append("\t\t\tchildren = (")
for c in main_children:
    lines.append(f"\t\t\t\t{c} /* { 'Sources' if c == ref('sources_group') else 'Products' } */,")
for rf in resource_file_refs:
    name = RESOURCE_FILES[resource_file_refs.index(rf)].split("/")[-1]
    lines.append(f"\t\t\t\t{rf} /* {name} */,")
lines.append("\t\t\t);")
lines.append(f"\t\t\tpath = {PROJECT_NAME};")
lines.append("\t\t\tsourceTree = \"<group>\";")
lines.append("\t\t};")

lines.append("")

lines.append(f"\t\t{ref('sources_group')} /* Sources */ = {{")
lines.append("\t\t\tisa = PBXGroup;")
lines.append("\t\t\tchildren = (")
for fr in source_file_refs:
    idx = source_file_refs.index(fr)
    name = SOURCE_FILES[idx].split("/")[-1]
    lines.append(f"\t\t\t\t{fr} /* {name} */,")
lines.append("\t\t\t);")
lines.append("\t\t\tpath = Sources;")
lines.append("\t\t\tsourceTree = \"<group>\";")
lines.append("\t\t};")

lines.append("")

lines.append(f"\t\t{ref('products_group')} /* Products */ = {{")
lines.append("\t\t\tisa = PBXGroup;")
lines.append("\t\t\tchildren = (")
lines.append(f"\t\t\t\t{product_ref} /* {PRODUCT_NAME}.app */,")
lines.append("\t\t\t);")
lines.append("\t\t\tsourceTree = \"<group>\";")
lines.append("\t\t};")

lines.append("")

# --- PBXNativeTarget ---
target_ref = ref("target")
lines.append(f"\t\t{target_ref} /* {PRODUCT_NAME} */ = {{")
lines.append("\t\t\tisa = PBXNativeTarget;")
lines.append("\t\t\tbuildConfigurationList = " + ref("build_config_list") + " /* Build configuration list for PBXNativeTarget \"" + PRODUCT_NAME + "\"; */;")
lines.append("\t\t\tbuildPhases = (")
lines.append(f"\t\t\t\t{ref('build_phase_sources')} /* Sources */,")
lines.append(f"\t\t\t\t{ref('build_phase_resources')} /* Resources */,")
lines.append(f"\t\t\t\t{ref('build_phase_frameworks')} /* Frameworks */,")
lines.append("\t\t\t);")
lines.append("\t\t\tbuildRules = (")
lines.append("\t\t\t);")
lines.append(f"\t\t\tdependencies = (")
lines.append("\t\t\t);")
lines.append(f"\t\t\tname = {PRODUCT_NAME};")
lines.append(f"\t\t\tproductName = {PRODUCT_NAME};")
lines.append(f"\t\t\tproductReference = {product_ref} /* {PRODUCT_NAME}.app */;")
lines.append(f"\t\t\tproductType = \"com.apple.product-type.application\";")
lines.append("\t\t};")

lines.append("")

# --- PBXSourcesBuildPhase ---
lines.append(f"\t\t{ref('build_phase_sources')} /* Sources */ = {{")
lines.append("\t\t\tisa = PBXSourcesBuildPhase;")
lines.append("\t\t\tbuildActionMask = 2147483647;")
lines.append("\t\t\tfiles = (")
for i in range(len(SOURCE_FILES)):
    lines.append(f"\t\t\t\t{ref(f'file_{i}')} /* {SOURCE_FILES[i].split('/')[-1]} in Sources */,")
lines.append("\t\t\t);")
lines.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
lines.append("\t\t};")

lines.append("")

# --- PBXResourcesBuildPhase ---
lines.append(f"\t\t{ref('build_phase_resources')} /* Resources */ = {{")
lines.append("\t\t\tisa = PBXResourcesBuildPhase;")
lines.append("\t\t\tbuildActionMask = 2147483647;")
lines.append("\t\t\tfiles = (")
for i in range(len(RESOURCE_FILES)):
    lines.append(f"\t\t\t\t{ref(f'file_{len(SOURCE_FILES) + i}')} /* {RESOURCE_FILES[i].split('/')[-1]} in Resources */,")
lines.append("\t\t\t);")
lines.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
lines.append("\t\t};")

lines.append("")

# --- PBXFrameworksBuildPhase ---
lines.append(f"\t\t{ref('build_phase_frameworks')} /* Frameworks */ = {{")
lines.append("\t\t\tisa = PBXFrameworksBuildPhase;")
lines.append("\t\t\tbuildActionMask = 2147483647;")
lines.append("\t\t\tfiles = (")
for i, (name, _) in enumerate(FRAMEWORKS):
    lines.append(f"\t\t\t\t{ref(f'bframework_{i}')} /* {name} in Frameworks */,")
lines.append("\t\t\t);")
lines.append("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
lines.append("\t\t};")

lines.append("")

# --- XCBuildConfiguration ---
config_list = ref("build_config_list")
config_debug = ref("config_debug")
config_release = ref("config_release")

def build_settings(debug):
    sdk = "macosx"
    dep_target = "13.0"
    lines_out = []
    lines_out.append("ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;")
    lines_out.append("\t\t\t\tCLANG_ANALYZER_NUMBER_OBJECT_CONVERSION = YES_AGGRESSIVE;")
    lines_out.append("\t\t\t\tCLANG_CXX_LANGUAGE_STANDARD = \"gnu++20\";")
    lines_out.append("\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;")
    lines_out.append("\t\t\t\tCLANG_ENABLE_OBJC_WEAK = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_BLOCK_CAPTURE_AUTORELEASING = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_BOOL_CONVERSION = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_COMMA = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_CONSTANT_CONVERSION = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_DEPRECATED_DECLARATIONS = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_DOCUMENTATION_COMMENTS = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_EMPTY_BODY = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_ENUM_CONVERSION = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_INFINITE_RECURSION = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_INT_CONVERSION = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_NON_LITERAL_NULL_CONVERSION = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_OBJC_LITERAL_CONVERSION = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_OBJC_ROOT_CLASS = YES_ERROR;")
    lines_out.append("\t\t\t\tCLANG_WARN_QUOTED_INCLUDE_IN_FRAMEWORK_HEADER = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_RANGE_LOOP_ANALYSIS = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_STRICT_PROTOTYPES = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_SUSPICIOUS_MOVE = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN_UNREACHABLE_CODE = YES;")
    lines_out.append("\t\t\t\tCLANG_WARN__DUPLICATE_METHOD_MATCH = YES;")
    lines_out.append("\t\t\t\tCOPY_PHASE_STRIP = NO;")
    lines_out.append("\t\t\t\tDEBUG_INFORMATION_FORMAT = dwarf;")
    lines_out.append("\t\t\t\tENABLE_STRICT_OBJC_MSGSEND = YES;")
    lines_out.append("\t\t\t\tENABLE_TESTABILITY = YES;")
    lines_out.append("\t\t\t\tGCC_C_LANGUAGE_STANDARD = gnu11;")
    lines_out.append("\t\t\t\tGCC_DYNAMIC_NO_PIC = NO;")
    lines_out.append("\t\t\t\tGCC_NO_COMMON_BLOCKS = YES;")
    lines_out.append("\t\t\t\tGCC_PREPROCESSOR_DEFINITIONS = (")
    lines_out.append("\t\t\t\t\t\"$(inherited)\",")
    if debug:
        lines_out.append("\t\t\t\t\tDEBUG=1")
    lines_out.append("\t\t\t\t);")
    lines_out.append("\t\t\t\tGCC_WARN_64_TO_32_BIT_CONVERSION = YES;")
    lines_out.append("\t\t\t\tGCC_WARN_ABOUT_RETURN_TYPE = YES_ERROR;")
    lines_out.append("\t\t\t\tGCC_WARN_UNDECLARED_SELECTOR = YES;")
    lines_out.append("\t\t\t\tGCC_WARN_UNINITIALIZED_AUTOS = YES_AGGRESSIVE;")
    lines_out.append("\t\t\t\tGCC_WARN_UNUSED_FUNCTION = YES;")
    lines_out.append("\t\t\t\tGCC_WARN_UNUSED_VARIABLE = YES;")
    lines_out.append("\t\t\t\tMACOSX_DEPLOYMENT_TARGET = " + dep_target + ";")
    lines_out.append("\t\t\t\tMTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;")
    lines_out.append("\t\t\t\tMTL_FAST_MATH = YES;")
    lines_out.append("\t\t\t\tONLY_ACTIVE_ARCH = YES;")
    lines_out.append("\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = " + BUNDLE_ID + ";")
    lines_out.append("\t\t\t\tPRODUCT_NAME = \"$(TARGET_NAME)\";")
    lines_out.append("\t\t\t\"SDKROOT\" = " + sdk + ";")
    lines_out.append("\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = (")
    lines_out.append("\t\t\t\t\t\"$(inherited)\",")
    if debug:
        lines_out.append("\t\t\t\t\tDEBUG")
    lines_out.append("\t\t\t\t);")
    lines_out.append("\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-Onone\";")
    lines_out.append("\t\t\t\tSWIFT_VERSION = 5.0;")
    if not debug:
        lines_out.append("\t\t\t\tDEBUG_INFORMATION_FORMAT = \"dwarf-with-dsym\";")
        lines_out.append("\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = \"-O\";")
    lines_out.append("\t\t\t")
    return lines_out

lines.append(f"\t\t{config_debug} /* Debug */ = {{")
lines.append("\t\t\tisa = XCBuildConfiguration;")
lines.append("\t\t\tbuildSettings = (")
for s in build_settings(True):
    lines.append("\t\t\t\t" + s)
lines.append("\t\t\t);")
lines.append("\t\t\tname = Debug;")
lines.append("\t\t};")

lines.append("")

lines.append(f"\t\t{config_release} /* Release */ = {{")
lines.append("\t\t\tisa = XCBuildConfiguration;")
lines.append("\t\t\tbuildSettings = (")
for s in build_settings(False):
    lines.append("\t\t\t\t" + s)
lines.append("\t\t\t);")
lines.append("\t\t\tname = Release;")
lines.append("\t\t};")

lines.append("")

# --- XCConfigurationList ---
lines.append(f"\t\t{config_list} /* Build configuration list for PBXNativeTarget \"{PRODUCT_NAME}\" */ = {{")
lines.append("\t\t\tisa = XCConfigurationList;")
lines.append("\t\t\tbuildConfigurations = (")
lines.append(f"\t\t\t\t{config_debug} /* Debug */,")
lines.append(f"\t\t\t\t{config_release} /* Release */,")
lines.append("\t\t\t);")
lines.append(f"\t\t\tdefaultConfigurationIsVisible = 0;")
lines.append(f"\t\t\tdefaultConfigurationName = Release;")
lines.append("\t\t};")

lines.append("")

# --- PBXProject ---
proj_ref = ref("project")
lines.append(f"\t\t{proj_ref} /* Project object */ = {{")
lines.append("\t\t\tisa = PBXProject;")
lines.append("\t\t\tattributes = {")
lines.append("\t\t\t\tBuildIndependentTargetsInParallel = YES;")
lines.append("\t\t\t\tLastSwiftUpdateCheck = 1500;")
lines.append("\t\t\t\tLastUpgradeCheck = 1500;")
lines.append("\t\t\t\tTargetAttributes = {")
lines.append(f"\t\t\t\t\t{target_ref} = {{")
lines.append("\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;")
lines.append("\t\t\t\t\t};")
lines.append("\t\t\t\t};")
lines.append("\t\t\t};")
lines.append(f"\t\t\tbuildConfigurationList = {config_list} /* Build configuration list for PBXProject \"{PROJECT_NAME}\"; */;")
lines.append("\t\t\tcompatibilityVersion = \"Xcode 15.0\";")
lines.append("\t\t\tdevelopmentRegion = en;")
lines.append(f"\t\t\thasScannedForEncodings = 0;")
lines.append("\t\t\tknownRegions = (")
lines.append("\t\t\t\ten,")
lines.append("\t\t\t);")
lines.append(f"\t\t\tmainGroup = {ref('main_group')};")
lines.append(f"\t\t\tproductRefGroup = {ref('products_group')};")
lines.append(f"\t\t\tprojectDirPath = \"\";")
lines.append(f"\t\t\tprojectRoot = \"\";")
lines.append("\t\t\ttargets = (")
lines.append(f"\t\t\t\t{target_ref} /* {PRODUCT_NAME} */,")
lines.append("\t\t\t);")
lines.append("\t\t};")

lines.append("}")
lines.append("")
content = "\n".join(lines)

# Write project.pbxproj
import os
proj_dir = os.path.expanduser("~/repo/youtubeDowloader/YT TV Downloader/YT TV Downloader.xcodeproj")
os.makedirs(proj_dir, exist_ok=True)
with open(os.path.join(proj_dir, "project.pbxproj"), "w") as f:
    f.write(content)

# Create [project].xcodeproj/xcshareddata/xcschemes? Not strictly needed.
# Create a minimal workspace
workspace_dir = os.path.expanduser("~/repo/youtubeDownloader/YT TV Downloader/YT TV Downloader.xcodeproj")
xcshared = os.path.join(workspace_dir, "xcshareddata")
os.makedirs(xcshared, exist_ok=True)
# Workspace file at same level as xcodeproj
ws_path = os.path.expanduser("~/repo/youtubeDownloader/YT TV Downloader/YT TV Downloader.xcworkspace")
os.makedirs(ws_path, exist_ok=True)
with open(os.path.join(ws_path, "contents.xcworkspacedata"), "w") as f:
    f.write('<?xml version="1.0" encoding="UTF-8"?>\n<Workspace version = "1.0">\n   <FileRef location = "group:YT TV Downloader.xcodeproj"/>\n</Workspace>\n')

# Create scheme
schemes_dir = os.path.join(xcshared, "xcschemes")
os.makedirs(schemes_dir, exist_ok=True)
scheme_content = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1500"
   version = "1.3">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntry
         buildForTesting = "YES"
         buildForRunning = "YES"
         buildForProfiling = "YES"
         buildForArchiving = "YES"
         buildForAnalyzing = "YES">
         <BuildableReference
            BuildableIdentifier = "Primary"
            BlueprintIdentifier = "{target_ref}"
            BuildableName = "{PRODUCT_NAME}.app"
            BlueprintName = "{PRODUCT_NAME}"
            ReferencedContainer = "container:YT TV Downloader.xcodeproj">
         </BuildableReference>
      </BuildActionEntry>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB">
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentErrorsOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable>
         <BuildableReference
            BuildableIdentifier = "Primary"
            BlueprintIdentifier = "{target_ref}"
            BuildableName = "{PRODUCT_NAME}.app"
            BlueprintName = "{PRODUCT_NAME}"
            ReferencedContainer = "container:YT TV Downloader.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal">
      <BuildableProductRunnable>
         <BuildableReference
            BuildableIdentifier = "Primary"
            BlueprintIdentifier = "{target_ref}"
            BuildableName = "{PRODUCT_NAME}.app"
            BlueprintName = "{PRODUCT_NAME}"
            ReferencedContainer = "container:YT TV Downloader.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction>
      <BuildableProductRunnable>
         <BuildableReference
            BuildableIdentifier = "Primary"
            BlueprintIdentifier = "{target_ref}"
            BuildableName = "{PRODUCT_NAME}.app"
            BlueprintName = "{PRODUCT_NAME}"
            ReferencedContainer = "container:YT TV Downloader.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>'''
with open(os.path.join(schemes_dir, f"{PRODUCT_NAME}.xcscheme"), "w") as f:
    f.write(scheme_content)

# Scheme management plist
with open(os.path.join(xcshared, "xcschemes", "xcschememanagement.plist"), "w") as f:
    f.write('<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0">\n<dict>\n   <key>SchemeUserState</key>\n   <dict>\n      <key>YT_TV_Downloader.xcscheme</key>\n      <dict>\n         <key>orderHint</key>\n         <integer>0</integer>\n      </dict>\n   </dict>\n</dict>\n</plist>\n')

print("Xcode project generated successfully.")
print(f"Project: {proj_dir}")

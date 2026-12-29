import SwiftUI
public struct DeepCleanView: View { @Bindable var appState: AppState; public var body: some View { Text("DeepClean") } }
public struct DiskLensView: View { @Bindable var appState: AppState; public var body: some View { Text("DiskLens") } }
public struct UninstallerView: View { @Bindable var appState: AppState; public var body: some View { Text("Uninstaller") } }
public struct SystemMonitorView: View { @Bindable var appState: AppState; public var body: some View { Text("Monitor") } }
public struct SettingsView: View { @Bindable var appState: AppState; public var body: some View { Text("Settings") } }

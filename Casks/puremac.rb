cask "puremac" do
  version "1.1.0"
  sha256 "657e79086b1170d1a22a2084afb590cba86ff9463c7bd7c5cce706ae1ad4c227"

  url "https://github.com/haevynx/PureMac/releases/download/v#{version}/PureMac-#{version}-arm64.dmg"
  name "PureMac"
  desc "Native SwiftUI macOS cleaner, real RAM booster, disk lens, WidgetKit & live Menu Bar"
  homepage "https://haevynx.github.io/PureMac/"

  depends_on macos: ">= :sequoia"
  depends_on arch: :arm64

  app "PureMac.app"

  postflight do
    system_command "/usr/bin/xattr",
                   args: ["-cr", "#{appdir}/PureMac.app"],
                   sudo: false
    widget = "#{appdir}/PureMac.app/Contents/PlugIns/PureMacWidget.appex"
    if File.exist?(widget)
      system_command "/usr/bin/pluginkit", args: ["-a", widget], sudo: false
      system_command "/usr/bin/pluginkit", args: ["-e", "use", "-i", "com.puremac.app.widget"], sudo: false
    end
  end

  zap trash: [
    "~/Library/Preferences/com.puremac.app.plist",
    "~/Library/Caches/com.puremac.app",
  ]
end

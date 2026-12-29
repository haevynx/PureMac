cask "puremac" do
  version "1.0.0"
  sha256 "c044ce13dab460af30c9e1fbab241df0b14c34bd2850cbf2dbb024691b1c6c2e"

  url "https://github.com/haevynx/PureMac/releases/download/v#{version}/PureMac-#{version}-arm64.dmg"
  name "PureMac"
  desc "Native SwiftUI macOS cleaner, real RAM booster, disk lens & live Menu Bar"
  homepage "https://haevynx.github.io/PureMac/"

  depends_on macos: ">= :sequoia"
  depends_on arch: :arm64

  app "PureMac.app"

  postflight do
    system_command "/usr/bin/xattr",
                   args: ["-cr", "#{appdir}/PureMac.app"],
                   sudo: false
  end

  zap trash: [
    "~/Library/Preferences/com.puremac.app.plist",
    "~/Library/Caches/com.puremac.app",
  ]
end

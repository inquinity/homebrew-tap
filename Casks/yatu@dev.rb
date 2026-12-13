# The dev track (docs/RELEASING.md in this tap, "Dev track"): the newer of the latest release and the
# latest published dev build. Yatu's release stages write this cask; the version carries the build
# number so that `brew upgrade` moves from a dev build to the release of the same version.
cask "yatu@dev" do
  version "1.0.2,1"
  # Verified against the asset downloaded from the release, not the local
  # build: re-notarizing changes the file, so a hash taken before upload can
  # be stale.
  sha256 "98f3a2dcb9caf057078eb72d9b5eb74c7e9b9f1a0568998be2da647e51af82e9"

  url "https://github.com/inquinity/yatu/releases/download/v#{version.csv.first}/Yatu-#{version.csv.first}.dmg"
  name "Yatu"
  desc "Finder toolbar button that opens a terminal at the current folder (dev builds)"
  homepage "https://github.com/inquinity/yatu"

  # No livecheck can give <version>,<build>: a release's tag carries no build number.
  livecheck do
    skip "Written by Yatu's release stages"
  end

  conflicts_with cask: "yatu"

  # Yatu's own floor, set in Package.swift. Older Macs are served by the
  # openinterminal-lite-inquinity cask, which stays in this tap on purpose.
  depends_on macos: :ventura

  app "Yatu.app"

  uninstall quit: [
    "com.altmansoftwaredesign.yatu",
    # The Finder extension is a separate process and outlives the app.
    "com.altmansoftwaredesign.yatu.findersync",
  ]

  zap trash: [
    # The sandboxed extension gets its own container, which the app does not
    # share. Missing this leaves the icon cache and resolution state behind.
    "~/Library/Containers/com.altmansoftwaredesign.yatu.findersync",
    "~/Library/Preferences/com.altmansoftwaredesign.yatu.plist",
    "~/Library/Saved Application State/com.altmansoftwaredesign.yatu.savedState",
  ]

  caveats <<~EOS
    Yatu's toolbar button is a Finder extension that you must turn on yourself.
    Setup instructions: https://github.com/inquinity/yatu#install
  EOS
end

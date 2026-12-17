# The dev track (docs/RELEASING.md in this tap, "Dev track"): the newer of the latest release and the
# latest published dev build. Sidebar Icons' release stages write this cask; the version carries the build
# number so that `brew upgrade` moves from a dev build to the release of the same version.
cask "sidebar-icons@dev" do
  version "0.5.5,18"
  sha256 "623245c24bbf77b3524b0c0113cdcc0c605bc7caf440d5a5fd79be940e19302d"

  url "https://github.com/inquinity/sidebar-icons/releases/download/dev-#{version.csv.first}-#{version.csv.second}/sidebar-icons-#{version.csv.first}-#{version.csv.second}.zip"
  name "Sidebar Icons"
  desc "Custom icons for folders in the Finder sidebar (dev builds)"
  homepage "https://github.com/inquinity/sidebar-icons"

  # No livecheck can give <version>,<build>: a release's tag carries no build number.
  livecheck do
    skip "Written by Sidebar Icons' release stages"
  end

  conflicts_with cask: "sidebar-icons"
  depends_on macos: :golden_gate

  app "sidebar-icons.app"

  uninstall quit: "com.altmansoftwaredesign.sidebaricons"

  # No zap stanza: the icons you set stay in Finder's sidebar, and removing the app's stored
  # configuration would leave them with no way to be reset from the app.
end

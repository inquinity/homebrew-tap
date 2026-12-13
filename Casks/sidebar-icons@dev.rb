# The dev track (docs/RELEASING.md in this tap, "Dev track"): the newer of the latest release and the
# latest published dev build. Sidebar Icons' release stages write this cask; the version carries the build
# number so that `brew upgrade` moves from a dev build to the release of the same version.
cask "sidebar-icons@dev" do
  version "0.5.4,13"
  sha256 "3192bfa5106d342c3247e9bea914424cc25edb6cd638b59e42c8cdaa6c526b2f"

  url "https://github.com/inquinity/sidebar-icons/releases/download/v#{version.csv.first}/sidebar-icons-#{version.csv.first}.zip"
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

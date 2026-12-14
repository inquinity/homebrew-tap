# The dev track (docs/RELEASING.md in this tap, "Dev track"): the newer of the latest release and the
# latest published dev build. Belvedere's release stages write this cask; the version carries the build
# number so that `brew upgrade` moves from a dev build to the release of the same version.
cask "belvedere@dev" do
  version "2.3.1,42"
  sha256 "4c05d658441de5eb7108a6d3fb589de48312c20e430bb9b0bb0beee6760f8cc3"

  url "https://github.com/inquinity/belvedere/releases/download/dev-#{version.csv.first}-#{version.csv.second}/Belvedere-#{version.csv.first}-#{version.csv.second}.dmg"
  name "Belvedere"
  desc "Hardened Markdown reader with Quick Look previews (dev builds)"
  homepage "https://github.com/inquinity/belvedere"

  # No livecheck can give <version>,<build>: a release's tag carries no build number.
  livecheck do
    skip "Written by Belvedere's release stages"
  end

  conflicts_with cask: "belvedere"
  depends_on macos: :tahoe

  app "Belvedere.app"

  uninstall quit: "com.altmansoftwaredesign.belvedere"

  # The app and its Quick Look extension are sandboxed separately and share an
  # app group. The "--DEVELOPMENT_TEAM-" folders come from releases through
  # 1.2.4, which were signed with the group's name unexpanded.
  zap trash: [
    "~/Library/Application Scripts/--DEVELOPMENT_TEAM-.com.altmansoftwaredesign.belvedere",
    "~/Library/Application Scripts/45GJWJVQN2.com.altmansoftwaredesign.belvedere",
    "~/Library/Application Scripts/com.altmansoftwaredesign.belvedere",
    "~/Library/Application Scripts/com.altmansoftwaredesign.belvedere.quick-look",
    "~/Library/Containers/com.altmansoftwaredesign.belvedere",
    "~/Library/Containers/com.altmansoftwaredesign.belvedere.quick-look",
    "~/Library/Group Containers/--DEVELOPMENT_TEAM-.com.altmansoftwaredesign.belvedere",
    "~/Library/Group Containers/45GJWJVQN2.com.altmansoftwaredesign.belvedere",
  ]
end

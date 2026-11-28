cask "sidebar-icons" do
  version "0.4.0"
  sha256 "e5a0facf44fd4c89a12f0b4a43c701abc4f89ca507c23d3b9cd6aab50625f36d"

  url "https://github.com/inquinity/sidebar-icons/releases/download/v#{version}/sidebar-icons-#{version}.zip"
  name "Sidebar Icons"
  desc "Custom icons for folders in the Finder sidebar"
  homepage "https://github.com/inquinity/sidebar-icons"

  # Releases are pre-releases until 1.0.0, which :github_latest skips.
  livecheck do
    url :url
    strategy :github_releases
  end

  depends_on macos: :golden_gate

  app "sidebar-icons.app"

  uninstall quit: "com.altmansoftwaredesign.sidebaricons"

  # No zap stanza: the icons you set stay in Finder's sidebar, and removing the app's stored
  # configuration would leave them with no way to be reset from the app.
end

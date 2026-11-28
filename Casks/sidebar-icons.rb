cask "sidebar-icons" do
  version "0.5.0"
  sha256 "45b70aa922b0b3b7423c529a475f5b4afafa87fcfef297c39d90c3a666235539"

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

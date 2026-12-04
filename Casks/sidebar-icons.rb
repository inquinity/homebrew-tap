cask "sidebar-icons" do
  version "0.5.3"
  sha256 "631802a65e9c1f1d0c03db64d67b3aee841229f58e8c11ed5abd2b0f2cee84cf"

  url "https://github.com/inquinity/sidebar-icons/releases/download/v#{version}/sidebar-icons-#{version}.zip"
  name "Sidebar Icons"
  desc "Custom icons for folders in the Finder sidebar"
  homepage "https://github.com/inquinity/sidebar-icons"

  # Releases are pre-releases until 1.0.0. The default :github_releases strategy skips them, so
  # this block takes every published release instead. The tap's audit_exceptions allowlist covers
  # the audit's pre-release check; remove that entry at 1.0.0, when the audit starts to flag it.
  livecheck do
    url :url
    strategy :github_releases do |json, _regex|
      json.filter_map do |release|
        next if release["draft"]

        release["tag_name"]&.[](/^v(\d+(?:\.\d+)+)$/, 1)
      end
    end
  end

  depends_on macos: :golden_gate

  app "sidebar-icons.app"

  uninstall quit: "com.altmansoftwaredesign.sidebaricons"

  # No zap stanza: the icons you set stay in Finder's sidebar, and removing the app's stored
  # configuration would leave them with no way to be reset from the app.
end

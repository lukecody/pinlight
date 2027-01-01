cask "pinlight" do
  version "2.5.0"
  sha256 "ab48f614a27b9227b57e58cbf16a3a16ebc4be2e08c601a3eb1b71a308b1553e"

  url "https://github.com/lukecody/pinlight/releases/download/v#{version}/Pinlight.dmg"
  name "Pinlight"
  desc "Control Philips Hue lights, rooms and zones from the Mac menu bar"
  homepage "https://lukecody.github.io/pinlight/"

  depends_on macos: :ventura

  app "Pinlight.app"

  caveats <<~EOS
    This preview is ad hoc signed and has not been notarised by Apple.
    macOS may block the first launch. See the setup and signing notes at
    https://lukecody.github.io/pinlight/setup/
  EOS
end

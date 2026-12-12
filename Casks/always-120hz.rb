cask "always-120hz" do
  version "1.1.1"
  sha256 "92a11915e44b8f9e466e68160c801bbd4ae847148c394c93ce3f3dbbb8fc5ddc"

  url "file://#{File.expand_path("../Archives/Always-120Hz-for-MacBook-#{version}-macOS.zip", __dir__)}"
  name "Always 120Hz for MacBook"
  desc "Request 120 Hz on MacBook Pro and compare system power use"
  homepage "https://github.com/Arirgas/homebrew-always-120hz-for-macbook"

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Always 120Hz for MacBook.app"

  uninstall quit: "app.pulse120.macos"

  zap trash: "~/Library/Preferences/app.pulse120.macos.plist"
end

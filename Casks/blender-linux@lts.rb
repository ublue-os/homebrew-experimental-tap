cask "blender-linux@lts" do
  version "5.2.6"
  sha256 "cb46b4a3f2cb033e4a1813d024ca5b184bd8738194e5aca8e6d313cd8a4cde4e"

  url "https://download.blender.org/release/Blender#{version.major_minor}/blender-#{version}-linux-x64.tar.xz"
  name "Blender LTS"
  desc "3D creation suite"
  homepage "https://www.blender.org/"

  # Switch series manually when Blender announces a new LTS release.
  livecheck do
    url "https://download.blender.org/release/Blender#{version.major_minor}/"
    regex(/href=.*?blender-(\d+(?:\.\d+)+)-linux-x64\.tar\.xz/i)
  end

  conflicts_with cask: "blender-linux"
  depends_on arch: :x86_64
  depends_on linux: :any

  binary "blender-#{version}-linux-x64/blender"
  artifact "blender-#{version}-linux-x64/blender.desktop",
           target: "#{Dir.home}/.local/share/applications/blender.desktop"

  preflight_steps do
    mkdir_p ".local/share/applications", base: :home
    # Desktop sessions may not have Homebrew on PATH.
    inreplace "blender-{{version}}-linux-x64/blender.desktop",
              "Exec=blender", "Exec={{staged_path}}/blender-{{version}}-linux-x64/blender"
    inreplace "blender-{{version}}-linux-x64/blender.desktop",
              "Icon=blender", "Icon={{staged_path}}/blender-{{version}}-linux-x64/blender.svg"
  end

  zap trash: [
    "~/.cache/blender",
    "~/.config/blender/#{version.major_minor}/config/userpref.blend",
  ]
end

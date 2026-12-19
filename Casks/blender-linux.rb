cask "blender-linux" do
  version "5.3.1"
  sha256 "32949925325bb85ee4273ea4c05841aa7abad81c5549c1543409f6824bc182fe"

  url "https://download.blender.org/release/Blender#{version.major_minor}/blender-#{version}-linux-x64.tar.xz"
  name "Blender"
  desc "3D creation suite"
  homepage "https://www.blender.org/"

  livecheck do
    url "https://download.blender.org/release/"
    regex(/href=.*?blender-(\d+(?:\.\d+)+)-linux-x64\.tar\.xz/i)
    strategy :page_match do |page, regex|
      # Each release series has its own directory.
      series = page.scan(%r{href="Blender(\d+\.\d+)/"}i).flatten.max_by { |v| Version.new(v) }
      next if series.blank?

      directory = Homebrew::Livecheck::Strategy.page_content(URI.join(@url, "Blender#{series}/").to_s)[:content]
      directory&.scan(regex)&.flatten
    end
  end

  conflicts_with cask: "blender-linux@lts"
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

cask "opencode-desktop-linux" do
  arch arm: "aarch64", intel: "x86_64"

  version "2.6.6"
  sha256 arm64_linux:  "7c177eec426b7c1420020f78ae45ace52ebc013974be0fb1393e251942ed3907",
         x86_64_linux: "cd18a8a0e828e339b3da8cb047b2976e23346f8d1084985eecff2cffbd1fe847"

  # 2.x desktop builds are not on GitHub releases; the anomalyco feed stops at
  # v1.18.32. Filenames are unchanged, so only the host differs.
  url "https://opencode.ai/files/bin/#{version}/opencode-desktop-linux-#{arch}.rpm"
  name "OpenCode"
  desc "Open source AI coding agent desktop client"
  homepage "https://opencode.ai/"

  # The updater endpoint the app itself calls, and the only machine-readable
  # source for 2.x. It returns the newest version whatever version= says, so
  # take both sha256 values from metadata.files here on a bump.
  livecheck do
    url "https://opencode.ai/update/api/latest/desktop/opencode/?arch=x86_64&version=#{version}"
    strategy :json do |json|
      json["version"]
    end
  end

  depends_on formula: "cpio"
  depends_on formula: "gtk+3"
  depends_on formula: "rpm2cpio"
  depends_on linux: :any

  # 2.6.x RPMs ship ai.opencode and opencode.png. The desktop file's
  # Icon= key is opencode, so the installed icon must keep that basename.
  binary "opt/OpenCode/ai.opencode", target: "opencode-desktop"
  artifact "usr/share/applications/opencode-desktop.desktop",
           target: "#{Dir.home}/.local/share/applications/opencode-desktop.desktop"
  artifact "usr/share/applications/ai.opencode.desktop.desktop",
           target: "#{Dir.home}/.local/share/applications/ai.opencode.desktop.desktop"
  artifact "usr/share/icons/hicolor/32x32/apps/opencode.png",
           target: "#{Dir.home}/.local/share/icons/hicolor/32x32/apps/opencode.png"
  artifact "usr/share/icons/hicolor/64x64/apps/opencode.png",
           target: "#{Dir.home}/.local/share/icons/hicolor/64x64/apps/opencode.png"
  artifact "usr/share/icons/hicolor/128x128/apps/opencode.png",
           target: "#{Dir.home}/.local/share/icons/hicolor/128x128/apps/opencode.png"

  preflight_steps do
    # Normalise the arch-specific RPM filename, then split extraction.
    move "opencode-desktop-linux-*.rpm", "opencode-desktop.rpm", source_glob: true
    run "{{HOMEBREW_PREFIX}}/bin/rpm2cpio", args:        ["{{staged_path}}/opencode-desktop.rpm"],
                                            stdout_path: "opencode-desktop.cpio"
    run "{{HOMEBREW_PREFIX}}/bin/cpio", args: ["-idm", "--quiet"], stdin_path: "opencode-desktop.cpio",
        chdir: "{{staged_path}}"
    remove ["opencode-desktop.rpm", "opencode-desktop.cpio"]

    # Rewrite every discovered desktop file, mirroring the original
    # `Dir["#{staged_path}/usr/share/applications/*.desktop"].each` behaviour.
    run "sh", args: ["-c", <<~SH]
      for f in "{{staged_path}}"/usr/share/applications/*.desktop; do
        [ -f "$f" ] || continue
        sed -i 's#^Exec=.*#Exec={{HOMEBREW_PREFIX}}/bin/opencode-desktop %U#' "$f"
      done
    SH
  end

  zap trash: [
    "~/.cache/ai.opencode.desktop",
    "~/.config/ai.opencode.desktop",
    "~/.local/share/ai.opencode.desktop",
  ]
end

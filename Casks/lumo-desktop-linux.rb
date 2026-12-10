cask "lumo-desktop-linux" do
  os linux: "linux"

  version "0.5.11"
  sha256 "7ac7a2e6558df910a106fa2ef42a9a1009de0e3f70cc3dddb60c6b2aaf598649"

  url "https://proton.me/download/lumo/linux/#{version}/Lumo-#{version}-1.x86_64.rpm"
  name "Lumo"
  desc "Privacy-first AI assistant from Proton"
  homepage "https://lumo.proton.me/"

  # Same manifest the app's built-in Tauri updater reads
  livecheck do
    url "https://lumo.protondownload.com/desktop/linux/latest.json"
    strategy :json do |json|
      json["version"]
    end
  end

  depends_on arch: :x86_64
  depends_on formula: "cpio"
  depends_on formula: "libayatana-appindicator"
  depends_on formula: "patchelf"
  depends_on formula: "rpm2cpio"
  depends_on formula: "webkitgtk"
  depends_on linux: :any

  binary "usr/bin/lumo-desktop"
  # Wayland compositors map windows to launchers by app_id (`lumo-desktop`),
  # so the desktop file must be named after it, or KDE shows a fallback icon
  artifact "usr/share/applications/lumo.desktop",
           target: "#{Dir.home}/.local/share/applications/lumo-desktop.desktop"
  artifact "usr/share/icons/hicolor/32x32/apps/lumo-desktop.png",
           target: "#{Dir.home}/.local/share/icons/hicolor/32x32/apps/lumo-desktop.png"
  artifact "usr/share/icons/hicolor/128x128/apps/lumo-desktop.png",
           target: "#{Dir.home}/.local/share/icons/hicolor/128x128/apps/lumo-desktop.png"
  # Upstream ships the 2x icon under a non-standard `256x256@2` directory
  artifact "usr/share/icons/hicolor/256x256@2/apps/lumo-desktop.png",
           target: "#{Dir.home}/.local/share/icons/hicolor/256x256/apps/lumo-desktop.png"

  preflight_steps do
    run "sh",
        args: [
          "-c",
          "cd '{{staged_path}}' && '{{HOMEBREW_PREFIX}}/bin/rpm2cpio' " \
          "'{{staged_path}}/Lumo-{{version}}-1.x86_64.rpm' | " \
          "'{{HOMEBREW_PREFIX}}/bin/cpio' -idmu --quiet",
        ]
    remove "Lumo-{{version}}-1.x86_64.rpm"
    # The binary links libwebkit2gtk-4.1 and libayatana-appindicator3, which
    # immutable hosts (Bluefin/Aurora) lack. Resolve them, and the GTK/glib
    # stack they need, from Homebrew. RUNPATH rather than an LD_LIBRARY_PATH
    # wrapper so processes the app spawns (xdg-open, browsers) keep system libs.
    run "{{HOMEBREW_PREFIX}}/bin/patchelf",
        args: ["--set-rpath", "{{HOMEBREW_PREFIX}}/lib", "{{staged_path}}/usr/bin/lumo-desktop"]
    inreplace "usr/share/applications/lumo.desktop",
              /^Exec=.*/, "Exec={{HOMEBREW_PREFIX}}/bin/lumo-desktop %u"
  end

  zap trash: [
    "~/.cache/me.proton.lumo-app",
    "~/.config/me.proton.lumo-app",
    "~/.local/share/me.proton.lumo-app",
  ]
end

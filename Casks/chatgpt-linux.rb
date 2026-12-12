cask "chatgpt-linux" do
  arch arm: "aarch64", intel: "x86_64"
  deb_arch = on_arch_conditional arm: "arm64", intel: "amd64"
  os linux: "linux"

  version "26.1209.22210"
  sha256 arm64_linux:  "adb02301f67dd9f1309a4a9d647ea0ca47e7279f1264e84f7f6b44f8b217d02c",
         x86_64_linux: "96c227c54177b3d9d273f0e9e9be44b461262cbcd9ac1505e29151bd1f2b61d3"

  url "https://persistent.oaistatic.com/codex-app-prod/linux/rpm/#{arch}/chatgpt-#{version}-1.#{arch}.rpm"
  name "ChatGPT"
  desc "OpenAI's official ChatGPT desktop app"
  homepage "https://chatgpt.com/"

  livecheck do
    url "https://persistent.oaistatic.com/codex-app-prod/linux/deb/dists/stable/main/binary-#{deb_arch}/Packages"
    regex(/^Version:\s*(\d+(?:\.\d+)+)$/i)
  end

  depends_on formula: "cpio"
  depends_on formula: "rpm2cpio"
  depends_on linux: :any

  binary "usr/lib/chatgpt/codex-launcher", target: "chatgpt"
  artifact "usr/share/applications/chatgpt.desktop",
           target: "#{Dir.home}/.local/share/applications/chatgpt.desktop"
  artifact "usr/share/pixmaps/chatgpt.png",
           target: "#{Dir.home}/.local/share/icons/chatgpt.png"

  preflight_steps do
    # Rollback reuses the extracted files after the RPM has been removed.
    if_path_exists "chatgpt-{{version}}-1.{{arch}}.rpm" do
      run "bash",
          args:  [
            "-o", "pipefail", "-c",
            '"$1/rpm2cpio" "$2" | { "$1/cpio" -idmu --quiet; ret=$?; cat >/dev/null; exit "$ret"; }',
            "--", "{{HOMEBREW_PREFIX}}/bin", "chatgpt-{{version}}-1.{{arch}}.rpm"
          ],
          chdir: "{{staged_path}}"
      remove "chatgpt-{{version}}-1.{{arch}}.rpm"
    end

    inreplace "usr/share/applications/chatgpt.desktop", /^Exec=.*/,
              "Exec={{HOMEBREW_PREFIX}}/bin/chatgpt %U", audit_result: false
    inreplace "usr/share/applications/chatgpt.desktop", /^Icon=.*/, "Icon=chatgpt", audit_result: false
  end

  zap trash: [
        "~/.cache/ChatGPT",
        "~/.cache/Codex",
        "~/.config/ChatGPT",
        "~/.config/Codex",
        "~/.local/share/ChatGPT",
        "~/.local/share/Codex",
      ],
      rmdir: "~/.codex"
end

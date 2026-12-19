cask "chatgpt-linux" do
  arch arm: "aarch64", intel: "x86_64"
  deb_arch = on_arch_conditional arm: "arm64", intel: "amd64"
  os linux: "linux"

  version "26.1215.40051"
  sha256 arm64_linux:  "e6ff9762c2a11483c9cf00887af204499f9addb72dbc03facae44ccdc63908b8",
         x86_64_linux: "ab2d76367df0dc2b0ced84468cd2478b78b45deb7e121c8db5fbafd00dcefd38"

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

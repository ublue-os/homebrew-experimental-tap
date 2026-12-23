cask "emacs-app-linux" do
  arch arm: "arm64", intel: "amd64"

  version "30.2-18"
  sha256 arm64_linux:  "d2471179e3a7691148a585c04c573a9dc95ee26b448624f4a8131d73c2234698",
         x86_64_linux: "2d3d1c145fe8f0edf51f1275c5109eee116f98e2899498ca710ab96858fa0a70"

  url "https://github.com/daegalus/linux-app-builds/releases/download/emacs-pgtk-#{version}/emacs-pgtk-#{version.sub(/-.*/, "")}-fedora-latest-#{arch}.tar.gz"
  name "Emacs PGTK"
  desc "Text editor with PGTK support (Native Wayland and X11)"
  homepage "https://github.com/daegalus/linux-app-builds"

  livecheck do
    url :url
    regex(/^emacs-pgtk[._-]v?(\d+(?:\.\d+)+-\d+)$/i)
  end

  depends_on formula: "libgccjit"
  depends_on formula: "tree-sitter@0.25"
  depends_on linux: :any

  binary "emacs/run-emacs.sh", target: "emacs"
  binary "emacs/run-emacs.sh", target: "emacs-#{version.sub(/-.*/, "")}"
  binary "emacs/bin/emacsclient"
  binary "emacs/bin/ctags"
  binary "emacs/bin/ebrowse"
  binary "emacs/bin/etags"
  manpage "emacs/share/man/man1/ctags.1.gz"
  manpage "emacs/share/man/man1/ebrowse.1.gz"
  manpage "emacs/share/man/man1/emacs.1.gz"
  manpage "emacs/share/man/man1/emacsclient.1.gz"
  manpage "emacs/share/man/man1/etags.1.gz"
  artifact "emacs/lib", target: "#{HOMEBREW_PREFIX}/opt/emacs-app-linux/lib"
  artifact "emacs/share", target: "#{HOMEBREW_PREFIX}/opt/emacs-app-linux/share"
  artifact "emacs/libexec", target: "#{HOMEBREW_PREFIX}/opt/emacs-app-linux/libexec"

  preflight_steps do
    # Resolve the full upstream version and architecture from this payload, not
    # the host CPU, so the same serialized steps work on both Linux architectures.
    run "sh", args: ["-eu", "-c", <<~'SH']
      export LC_ALL=C
      emacs_version="{{version}}"
      emacs_version=${emacs_version%%-*}
      set -- "{{staged_path}}"/emacs-pgtk-"$emacs_version"-fedora-latest-*
      [ "$#" -eq 1 ] && [ -d "$1" ]
      payload=$1
      case "$payload" in
        *-arm64) target_triplet=aarch64-unknown-linux-gnu ;;
        *-amd64) target_triplet=x86_64-pc-linux-gnu ;;
        *) exit 1 ;;
      esac
      printf "emacs_version='%s'\ntarget_triplet='%s'\n" "$emacs_version" "$target_triplet" > "$payload/emacs-paths.sh"

      # Emacs finds this relative dump link next to its versioned binary.
      for dump in "$payload/libexec/emacs/$emacs_version/$target_triplet/"*.pdmp; do
        [ -e "$dump" ] || break
        ln -sf "../libexec/emacs/$emacs_version/$target_triplet/${dump##*/}" "$payload/bin/emacs-$emacs_version.pdmp"
        break
      done

      sed_in_place() {
        file=$1
        shift
        sed "$@" "$file" > "$file.tmp"
        mv "$file.tmp" "$file"
      }

      wm_class="emacs-$(printf '%s' "$emacs_version" | tr . -)"
      for name in emacs emacsclient emacs-mail emacsclient-mail; do
        desktop="$payload/share/applications/$name.desktop"
        [ -f "$desktop" ] || continue
        sed_in_place "$desktop" \
          -e 's#Exec=emacs#Exec={{HOMEBREW_PREFIX}}/bin/emacs#g' \
          -e 's#Exec=/usr/local/bin/emacs#Exec={{HOMEBREW_PREFIX}}/bin/emacs#g' \
          -e 's#Exec=/usr/local/bin/emacsclient#Exec={{HOMEBREW_PREFIX}}/bin/emacsclient#g' \
          -e 's#Exec=emacsclient#Exec={{HOMEBREW_PREFIX}}/bin/emacsclient#g' \
          -e 's#exec /usr/local/bin/emacsclient#exec {{HOMEBREW_PREFIX}}/bin/emacsclient#g' \
          -e 's#exec emacsclient#exec {{HOMEBREW_PREFIX}}/bin/emacsclient#g'
        if [ "$name" != emacs ]; then
          sed_in_place "$desktop" '/^StartupWMClass=.*/Id'
        elif grep -qi '^StartupWMClass=' "$desktop"; then
          sed_in_place "$desktop" "s/^StartupWMClass=.*/StartupWMClass=$wm_class/I"
        elif grep -qi '^StartupNotify=' "$desktop"; then
          sed_in_place "$desktop" "0,/^StartupNotify=.*$/Is//&\nStartupWMClass=$wm_class/"
        elif grep -qi '^Categories=' "$desktop"; then
          sed_in_place "$desktop" "0,/^Categories=.*$/Is//StartupWMClass=$wm_class\n&/"
        else
          printf '\nStartupWMClass=%s\n' "$wm_class" >> "$desktop"
        fi
      done
    SH
    # Linux sandbox setup creates the future inreplace path as a directory.
    # Clear that cask-owned placeholder before moving the extracted payload.
    remove "emacs", recursive: true
    move "emacs-pgtk-*-fedora-latest-*", "emacs", source_glob: true
    set_permissions "emacs/run-emacs.sh", "+x"

    inreplace "emacs/run-emacs.sh",
              'SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"',
              'SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"',
              audit_result: false

    inreplace(
      "emacs/run-emacs.sh",
      %r{# Add Homebrew paths.*?\n  export LD_LIBRARY_PATH="/home/linuxbrew/\.linuxbrew/lib:\$LD_LIBRARY_PATH"\nfi}m,
      <<~PATHS,
        # Add Homebrew paths if they exist (for systems like immutable distros)
        if [ -d "{{HOMEBREW_PREFIX}}/lib" ]; then
          export LD_LIBRARY_PATH="{{HOMEBREW_PREFIX}}/lib:$LD_LIBRARY_PATH"
        fi
        # Add libgccjit (required for native compilation)
        if [ -d "{{HOMEBREW_PREFIX}}/opt/libgccjit/lib/gcc/current" ]; then
          export LD_LIBRARY_PATH="{{HOMEBREW_PREFIX}}/opt/libgccjit/lib/gcc/current:$LD_LIBRARY_PATH"
        fi
        # Add tree-sitter@0.25 (keg-only)
        if [ -d "{{HOMEBREW_PREFIX}}/opt/tree-sitter@0.25/lib" ]; then
          export LD_LIBRARY_PATH="{{HOMEBREW_PREFIX}}/opt/tree-sitter@0.25/lib:$LD_LIBRARY_PATH"
        fi
        # Add GCC and system CRT paths for libgccjit native compilation
        append_library_path() {
          case ":${LIBRARY_PATH:-}:" in
            *":$1:"*) ;;
            *) export LIBRARY_PATH="${LIBRARY_PATH:+$LIBRARY_PATH:}$1" ;;
          esac
        }
        arch="$(uname -m)"
        gcc_dir=""
        for dir in "{{HOMEBREW_PREFIX}}/opt/gcc/lib/gcc/current/gcc"/${arch}-*/*; do
          [ -f "$dir/crtbeginS.o" ] && gcc_dir="$dir"
        done
        if [ -n "$gcc_dir" ]; then
          append_library_path "$gcc_dir"
          [ -d "{{HOMEBREW_PREFIX}}/opt/gcc/lib/gcc/current" ] && append_library_path "{{HOMEBREW_PREFIX}}/opt/gcc/lib/gcc/current"
        else
          for dir in /usr/lib/gcc/${arch}-*/* /usr/lib64/gcc/${arch}-*/*; do
            [ -f "$dir/crtbeginS.o" ] && gcc_dir="$dir"
          done
          [ -n "$gcc_dir" ] && append_library_path "$gcc_dir"
        fi
        for dir in /usr/lib64 "/usr/lib/${arch}-linux-gnu" /usr/lib "{{HOMEBREW_PREFIX}}/opt/glibc/lib"; do
          if [ -f "$dir/crti.o" ]; then
            append_library_path "$dir"
            break
          fi
        done
      PATHS
      audit_result: false,
    )
    inreplace "emacs/run-emacs.sh",
              'export GSETTINGS_SCHEMA_DIR="$SCRIPT_DIR/share/glib-2.0/schemas"',
              <<~ENVVARS, audit_result: false
                export GSETTINGS_SCHEMA_DIR="$SCRIPT_DIR/share/glib-2.0/schemas"
                . "{{staged_path}}/emacs/emacs-paths.sh"

                # Use the linked opt tree, or fall back to the staged data.
                if [ -d "{{HOMEBREW_PREFIX}}/opt/emacs-app-linux/share/emacs/$emacs_version" ]; then
                  export EMACSDATA="{{HOMEBREW_PREFIX}}/opt/emacs-app-linux/share/emacs/$emacs_version/etc"
                  export EMACSPATH="{{HOMEBREW_PREFIX}}/opt/emacs-app-linux/libexec/emacs/$emacs_version/$target_triplet"
                  export EMACSDOC="{{HOMEBREW_PREFIX}}/opt/emacs-app-linux/share/emacs/$emacs_version/etc"
                  export EMACSLOADPATH="{{HOMEBREW_PREFIX}}/opt/emacs-app-linux/share/emacs/$emacs_version/lisp:{{HOMEBREW_PREFIX}}/opt/emacs-app-linux/share/emacs/$emacs_version/site-lisp:{{HOMEBREW_PREFIX}}/opt/emacs-app-linux/share/emacs/site-lisp"
                  export EMACSNATIVELOADPATH="{{HOMEBREW_PREFIX}}/opt/emacs-app-linux/lib/emacs/$emacs_version/native-lisp"
                else
                  export EMACSDATA="$SCRIPT_DIR/share/emacs/$emacs_version/etc"
                  export EMACSPATH="$SCRIPT_DIR/bin"
                  export EMACSDOC="$SCRIPT_DIR/share/emacs/$emacs_version/etc"
                  export EMACSLOADPATH="$SCRIPT_DIR/share/emacs/$emacs_version/lisp:$SCRIPT_DIR/share/emacs/$emacs_version/site-lisp:$SCRIPT_DIR/share/emacs/site-lisp"
                  export EMACSNATIVELOADPATH="$SCRIPT_DIR/lib/emacs/$emacs_version/native-lisp"
                fi
              ENVVARS
  end

  postflight_steps do
    mkdir_p ".local/share/applications", base: :home
    mkdir_p ".local/share/icons/hicolor", base: :home
    mkdir_p ".local/share/glib-2.0/schemas", base: :home

    if_path_exists "opt/emacs-app-linux/share/glib-2.0/schemas/org.gnu.emacs.defaults.gschema.xml",
                   base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/glib-2.0/schemas/org.gnu.emacs.defaults.gschema.xml",
           ".local/share/glib-2.0/schemas/org.gnu.emacs.defaults.gschema.xml",
           source_base: :homebrew_prefix, target_base: :home
    end

    if_path_exists "opt/emacs-app-linux/share/icons/hicolor/16x16/apps/emacs.png", base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/icons/hicolor/16x16/apps/emacs.png",
           ".local/share/icons/hicolor/16x16/apps/emacs.png", source_base: :homebrew_prefix, target_base: :home
    end
    if_path_exists "opt/emacs-app-linux/share/icons/hicolor/24x24/apps/emacs.png", base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/icons/hicolor/24x24/apps/emacs.png",
           ".local/share/icons/hicolor/24x24/apps/emacs.png", source_base: :homebrew_prefix, target_base: :home
    end
    if_path_exists "opt/emacs-app-linux/share/icons/hicolor/32x32/apps/emacs.png", base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/icons/hicolor/32x32/apps/emacs.png",
           ".local/share/icons/hicolor/32x32/apps/emacs.png", source_base: :homebrew_prefix, target_base: :home
    end
    if_path_exists "opt/emacs-app-linux/share/icons/hicolor/48x48/apps/emacs.png", base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/icons/hicolor/48x48/apps/emacs.png",
           ".local/share/icons/hicolor/48x48/apps/emacs.png", source_base: :homebrew_prefix, target_base: :home
    end
    if_path_exists "opt/emacs-app-linux/share/icons/hicolor/128x128/apps/emacs.png", base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/icons/hicolor/128x128/apps/emacs.png",
           ".local/share/icons/hicolor/128x128/apps/emacs.png", source_base: :homebrew_prefix, target_base: :home
    end
    if_path_exists "opt/emacs-app-linux/share/icons/hicolor/scalable/apps/emacs.svg", base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/icons/hicolor/scalable/apps/emacs.svg",
           ".local/share/icons/hicolor/scalable/apps/emacs.svg", source_base: :homebrew_prefix, target_base: :home
    end

    if_path_exists "opt/emacs-app-linux/share/applications/emacs.desktop", base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/applications/emacs.desktop", ".local/share/applications/emacs.desktop",
           source_base: :homebrew_prefix, target_base: :home
    end
    if_path_exists "opt/emacs-app-linux/share/applications/emacsclient.desktop", base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/applications/emacsclient.desktop",
           ".local/share/applications/emacsclient.desktop", source_base: :homebrew_prefix, target_base: :home
    end
    if_path_exists "opt/emacs-app-linux/share/applications/emacs-mail.desktop", base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/applications/emacs-mail.desktop",
           ".local/share/applications/emacs-mail.desktop", source_base: :homebrew_prefix, target_base: :home
    end
    if_path_exists "opt/emacs-app-linux/share/applications/emacsclient-mail.desktop", base: :homebrew_prefix do
      copy "opt/emacs-app-linux/share/applications/emacsclient-mail.desktop",
           ".local/share/applications/emacsclient-mail.desktop", source_base: :homebrew_prefix, target_base: :home
    end

    mkdir_p "emacs-user-data"
    symlink ".local/share", "emacs-user-data/share", source_base: :home, overwrite: true
    if_path_exists "gtk-update-icon-cache", base: :search_path do
      run "gtk-update-icon-cache", args: ["{{staged_path}}/emacs-user-data/share/icons/hicolor", "-f", "-t"],
                                   must_succeed: false,
                                   writable_paths: [".local/share/icons/hicolor"], writable_base: :home
    end
    if_path_exists "update-desktop-database", base: :search_path do
      run "update-desktop-database", args: ["{{staged_path}}/emacs-user-data/share/applications"],
                                     must_succeed: false,
                                     writable_paths: [".local/share/applications"], writable_base: :home
    end
    if_path_exists "glib-compile-schemas", base: :search_path do
      run "glib-compile-schemas", args: ["{{staged_path}}/emacs-user-data/share/glib-2.0/schemas"],
                                  must_succeed: false,
                                  writable_paths: [".local/share/glib-2.0/schemas"], writable_base: :home
    end
  end

  uninstall_postflight_steps do
    remove [
      ".local/share/applications/emacs.desktop",
      ".local/share/applications/emacsclient.desktop",
      ".local/share/applications/emacs-mail.desktop",
      ".local/share/applications/emacsclient-mail.desktop",
      ".local/share/icons/hicolor/16x16/apps/emacs.png",
      ".local/share/icons/hicolor/24x24/apps/emacs.png",
      ".local/share/icons/hicolor/32x32/apps/emacs.png",
      ".local/share/icons/hicolor/48x48/apps/emacs.png",
      ".local/share/icons/hicolor/128x128/apps/emacs.png",
      ".local/share/icons/hicolor/scalable/apps/emacs.svg",
      ".local/share/glib-2.0/schemas/org.gnu.emacs.defaults.gschema.xml",
    ], base: :home

    mkdir_p "emacs-user-data"
    symlink ".local/share", "emacs-user-data/share", source_base: :home, overwrite: true
    if_path_exists "gtk-update-icon-cache", base: :search_path do
      run "gtk-update-icon-cache", args: ["{{staged_path}}/emacs-user-data/share/icons/hicolor", "-f", "-t"],
                                   must_succeed: false,
                                   writable_paths: [".local/share/icons/hicolor"], writable_base: :home
    end
    if_path_exists "update-desktop-database", base: :search_path do
      run "update-desktop-database", args: ["{{staged_path}}/emacs-user-data/share/applications"],
                                     must_succeed: false,
                                     writable_paths: [".local/share/applications"], writable_base: :home
    end
    if_path_exists "glib-compile-schemas", base: :search_path do
      run "glib-compile-schemas", args: ["{{staged_path}}/emacs-user-data/share/glib-2.0/schemas"],
                                  must_succeed: false,
                                  writable_paths: [".local/share/glib-2.0/schemas"], writable_base: :home
    end
  end
end

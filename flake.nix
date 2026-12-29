{
  description = "Aurora — an unofficial native Steam desktop client written in Rust";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
      cargoToml = builtins.fromTOML (builtins.readFile ./Cargo.toml);
      version = cargoToml.workspace.package.version;

      mkAurora =
        pkgs:
        let
          inherit (pkgs) lib;

          runtimeLibs = with pkgs; [
            dbus
            glib
            gtk3
            libGL
            libadwaita
            libpulseaudio
            libx11
            libxcb
            libxcursor
            libxi
            libxkbcommon
            libxrandr
            openssl
            sdl3
            systemdLibs
            vulkan-loader
            wayland
          ];

          htmlHelperLibs = with pkgs; [
            glib
            gtk3
            webkitgtk_4_1
          ];

          nativeBuildInputs = with pkgs; [
            cmake
            makeWrapper
            ninja
            pkg-config
          ];

          buildInputs = with pkgs; [
            dbus
            glib
            gtk3
            libayatana-appindicator
            libx11
            libxcb
            libxcursor
            libxi
            libxkbcommon
            libxrandr
            openssl
            sdl3
            systemdLibs
            wayland
            xdotool
          ];
        in
        pkgs.rustPlatform.buildRustPackage {
          pname = "aurora";
          inherit version;
          src = ./.;

          cargoLock.lockFile = ./Cargo.lock;

          cargoBuildFlags = [
            "-p"
            "aurora"
            "-p"
            "steamhost"
            "-p"
            "vk_overlay"
            "-p"
            "html_shim"
            "-p"
            "html_helper"
          ];

          cargoTestFlags = [
            "-p"
            "i18n"
            "-p"
            "ui"
            "-p"
            "vdf"
            "-p"
            "model"
            "-p"
            "store"
            "-p"
            "vk_overlay"
            "-p"
            "html_shim"
            "-p"
            "html_helper"
          ];

          inherit nativeBuildInputs buildInputs;

          postInstall = ''
            release_dir="target/${pkgs.stdenv.hostPlatform.rust.rustcTarget}/release"
            if [ ! -f "$release_dir/libVkLayer_aurora_overlay.so" ]; then
              release_dir="target/release"
            fi

            # Keep steamhost, aurora-html-helper, and the companion shared
            # libraries beside the aurora binary so current_exe().parent()
            # resolves them natively.
            install -d "$out/lib/aurora"
            mv "$out/bin/aurora" "$out/bin/steamhost" "$out/bin/aurora-html-helper" "$out/lib/aurora/"
            install -Dm755 "$release_dir/libVkLayer_aurora_overlay.so" "$out/lib/aurora/libVkLayer_aurora_overlay.so"
            install -Dm755 "$release_dir/libaurora_htmlsurface.so" "$out/lib/aurora/libaurora_htmlsurface.so"

            ln -s "$out/lib/aurora/libVkLayer_aurora_overlay.so" "$out/lib/libVkLayer_aurora_overlay.so"
            ln -s "$out/lib/aurora/libaurora_htmlsurface.so" "$out/lib/libaurora_htmlsurface.so"

            wrapProgram "$out/lib/aurora/aurora-html-helper" \
              --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath htmlHelperLibs}"

            makeWrapper "$out/lib/aurora/aurora" "$out/bin/aurora" \
              --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}" \
              --prefix PATH : "${lib.makeBinPath [ pkgs.ffmpeg ]}"

            install -d "$out/share/vulkan/implicit_layer.d"
            cat > "$out/share/vulkan/implicit_layer.d/VkLayer_aurora_overlay.json" <<EOF
            {
              "file_format_version": "1.1.2",
              "layer": {
                "name": "VK_LAYER_AURORA_overlay",
                "type": "GLOBAL",
                "library_path": "$out/lib/aurora/libVkLayer_aurora_overlay.so",
                "api_version": "1.3.0",
                "implementation_version": "1",
                "description": "Aurora in-game Vulkan overlay",
                "enable_environment": {
                  "AURORA_VK_OVERLAY": "1"
                },
                "disable_environment": {
                  "DISABLE_AURORA_OVERLAY": "1"
                }
              }
            }
            EOF

            install -Dm644 packaging/appimage/io.github.mollie2999.Aurora.desktop \
              "$out/share/applications/io.github.mollie2999.Aurora.desktop"
            install -Dm644 packaging/appimage/io.github.mollie2999.Aurora.appdata.xml \
              "$out/share/metainfo/io.github.mollie2999.Aurora.metainfo.xml"
            install -Dm644 assets/icon-256.png \
              "$out/share/icons/hicolor/256x256/apps/io.github.mollie2999.Aurora.png"
            install -Dm644 LICENSE "$out/share/licenses/aurora/LICENSE"
            install -Dm644 README.md "$out/share/doc/aurora/README.md"
          '';

          meta = {
            description = "Unofficial native Steam desktop client written in Rust";
            homepage = "https://github.com/mollie2999/Aurora";
            license = lib.licenses.mit;
            mainProgram = "aurora";
            platforms = supportedSystems;
          };
        };
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          aurora = mkAurora pkgs;
        in
        {
          default = aurora;
          inherit aurora;
        }
      );

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.aurora}/bin/aurora";
        };
      });

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          runtimeLibs = with pkgs; [
            dbus
            glib
            gtk3
            libGL
            libadwaita
            libpulseaudio
            libx11
            libxcb
            libxcursor
            libxi
            libxkbcommon
            libxrandr
            openssl
            sdl3
            systemdLibs
            vulkan-loader
            wayland
            webkitgtk_4_1
          ];
        in
        {
          default = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [
              cargo
              clippy
              cmake
              ninja
              pkg-config
              rust-analyzer
              rustc
              rustfmt
            ];

            buildInputs = with pkgs; [
              dbus
              glib
              gtk3
              libayatana-appindicator
              libx11
              libxcb
              libxcursor
              libxi
              libxkbcommon
              libxrandr
              openssl
              sdl3
              systemdLibs
              wayland
              xdotool
            ];

            LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath runtimeLibs;
            RUST_SRC_PATH = pkgs.rustPlatform.rustLibSrc;
          };
        }
      );
    };
}

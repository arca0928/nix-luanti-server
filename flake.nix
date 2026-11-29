{
    inputs = {
        nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable-small";

        flake-parts.url = "github:hercules-ci/flake-parts";

        minetest_game = {
            url = "github:luanti-org/minetest_game";
            flake = false;
        };

        areas = {
            url = "github:minetest-mods/areas";
            flake = false;
        };
    };

    outputs = inputs@{ flake-parts, ... }: flake-parts.lib.mkFlake { inherit inputs; } {
        systems = [ "x86_64-linux" "aarch64-linux" ];

        perSystem = { pkgs, lib, ... }:
        let 
            settings = {
                server_name = "Declarative Luanti Server";
                server_description = "Powered by Nix";
                server_announce = false;
                port = 30000;
                max_users = 8;
                creative_mode = false;
            };

            configFile = pkgs.writeText "luanti.conf" (
                lib.generators.toKeyValue { } settings
            );

            mods = {
                areas = inputs.areas;
            };

            game = pkgs.runCommand "minetest-game-with-mods" { } ''
                mkdir -p "$out"
                
                cp -rL "${inputs.minetest_game}/." "$out/"
                chmod -R u+w "$out"

                mkdir -p "$out/mods"

                ${lib.concatStringsSep "\n" (
                    lib.mapAttrsToList (name: path: ''
                        test ! -e "$out/mods/${name}"
                        mkdir -p "$out/mods/${name}"
                        cp -rL "${path}/." "$out/mods/${name}/"
                    '') mods
                )}
            '';

            games = pkgs.linkFarm "luanti-games" [
                {
                    name = "minetest_game";
                    path = game;
                }
            ];
        in
        {
            packages = {
                default = pkgs.writeShellApplication {
                    name = "luanti-server";

                    runtimeInputs = [ pkgs.coreutils ];

                    text = ''
                        export LUANTI_GAME_PATH="${games}"

                        world="''${LUANTI_SERVER_WORLD_DIR:-$HOME/srv/world}"
                        mkdir -p "$world"

                        exec ${lib.getExe pkgs.luanti-server} \
                            --world "$world" \
                            --gameid minetest \
                            --config "${configFile}" \
                            --logfile "" \
                            "$@"
                    '';
                };
            };
        };
    };
}

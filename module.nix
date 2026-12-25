self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.claude-desktop;
in
{
  options.programs.claude-desktop = {
    enable = lib.mkEnableOption "Claude Desktop";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.claude-desktop;
      defaultText = lib.literalExpression "claude-desktop.packages.\${system}.claude-desktop";
      description = "Claude Desktop package to install.";
    };

    code.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable nix-ld for the Claude Code binary downloaded by Claude Desktop.";
    };

    passwordStore = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "basic"
          "gnome-libsecret"
          "kwallet"
          "kwallet5"
          "kwallet6"
        ]
      );
      default = null;
      description = ''
        Chromium password store backend for Claude Desktop. When null, the
        launcher uses gnome-libsecret on non-KDE desktops and lets Electron
        pick the backend on KDE.
      '';
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        environment.systemPackages = [ cfg.package ];
        security.chromiumSuidSandbox.enable = lib.mkDefault true;
        xdg.portal.enable = lib.mkDefault true;
        xdg.portal.extraPortals = lib.mkDefault [ pkgs.xdg-desktop-portal-gtk ];
      }

      (lib.mkIf cfg.code.enable {
        programs.nix-ld.enable = lib.mkDefault true;
      })

      (lib.mkIf (cfg.passwordStore != null) {
        environment.sessionVariables.CLAUDE_NIX_PASSWORD_STORE = cfg.passwordStore;
      })
    ]
  );
}

{
  config,
  lib,
  pkgs,
  ...
}:
{
  home.packages = with pkgs; [
    # playwright-mcp
    gitea-mcp-server
  ];

  programs.mcp = {
    enable = true;
    servers = {
      context7 = {
        url = "https://mcp.context7.com/mcp";
        headers.CONTEXT7_API_KEY = "{file:${config.sops.secrets.context7_key.path}}";
      };

      devenv = {
        command = lib.getExe pkgs.devenv;
        args = [ "mcp" ];
      };

      github = {
        url = "https://api.githubcopilot.com/mcp/";
        headers.Authorization = "Bearer {file:${config.sops.secrets.mcp_github_pat.path}}";
      };

      solidcraft = {
        command = lib.getExe' pkgs.solidcraft "solidcraft-cli";
        args = [ "mcp" ];
      };

      searxng = {
        command = "uvx";
        args = [
          "--with"
          "mcp<2"
          "mcp-searxng"
        ];
        env.SEARXNG_URL = "https://search.musicaloft.com";
      };

      exa = {
        url = "https://mcp.exa.ai/mcp";
        headers.Authorization = "Bearer {file:${config.sops.secrets.exa_ai_key.path}}";
      };

      firefox = {
        command = "npx";
        args = [
          "@mozilla/firefox-devtools-mcp@latest"
          "--tool-preset"
          "developer"
        ];
      };
    };
  };
}

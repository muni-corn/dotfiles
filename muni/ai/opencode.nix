{
  config,
  pkgs,
  ...
}:
{
  home = {
    packages = [
      pkgs.bun

      # needed, for some reason
      pkgs.unzip
    ];

    sessionVariables = {
      OPENCODE_DISABLE_LSP_DOWNLOAD = "true";
      OPENCODE_ENABLE_EXA = "true";
    };
  };

  programs.opencode = {
    enable = true;
    enableMcpIntegration = true;

    context = ./context.md;
    # solidcraft's skills come from its own source so they match the installed version
    # (stringified because the option would otherwise merge the derivation as an attribute set)
    skills = "${pkgs.symlinkJoin {
      name = "opencode-skills";
      paths = [
        ./skills
        "${pkgs.solidcraft.src}/skills"
      ];

      # solidcraft's skills readme isn't a skill
      postBuild = "rm $out/README.md";
    }}";

    settings = {
      "$schema" = "https://opencode.ai/config.json";
      autoupdate = false;
      default_agent = "plan";

      # configure models
      model = "anthropic/claude-sonnet-5-6";
      small_model = "anthropic/claude-haiku-5-5";

      agents.plan.model = "anthropic/claude-opus-5-6";

      permissions = {
        edit = {
          "docs/plans/*" = "allow";
          "docs/notes/*" = "allow";
        };
        external_directory = {
          "~/.cargo/registry/src/**" = "allow";
        };
        write = {
          "docs/plans/*" = "allow";
          "docs/notes/*" = "allow";
        };
      };

      # configure api keys
      providers = {
        openai.settings.apiKey = "{file:${config.sops.secrets.opencode_openai_api_key.path}}";
        anthropic.settings.apiKey = "{file:${config.sops.secrets.opencode_anthropic_api_key.path}}";
      };
    };

    web = {
      enable = true;
      environmentFile = config.sops.secrets.opencode_web_pass.path;
    };
  };
}

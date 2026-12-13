{
  config,
  lib,
  pkgs,
  ...
}:
let
  # skills are taken from solidcraft's own source so they always match the installed version
  solidcraftSkills = [
    "solidcraft-checking"
    "solidcraft-editing"
    "solidcraft-mechanisms"
    "solidcraft-modeling"
    "solidcraft-reporting"
    "solidcraft-sheetmetal"
  ];
in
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
    skills = {
      git-commits = ./skills/git-commits.md;
    }
    // lib.genAttrs solidcraftSkills (name: "${pkgs.solidcraft.src}/skills/${name}");

    settings = {
      "$schema" = "https://opencode.ai/config.json";
      autoupdate = false;
      default_agent = "plan";

      # configure models
      model = "anthropic/claude-sonnet-5-5";
      small_model = "anthropic/claude-haiku-5-5";
      agent.plan.model = "anthropic/claude-opus-5-5";

      permission = {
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
      provider = {
        openai.options.apiKey = "{file:${config.sops.secrets.opencode_openai_api_key.path}}";
        anthropic = {
          options.apiKey = "{file:${config.sops.secrets.opencode_anthropic_api_key.path}}";
          models."claude-opus-5-5".variants = {
            low.thinking = {
              type = "adaptive";
              display = "summarized";
              effort = "low";
            };
            medium.thinking = {
              type = "adaptive";
              display = "summarized";
              effort = "medium";
            };
            high.thinking = {
              type = "adaptive";
              display = "summarized";
              effort = "high";
            };
            xhigh.thinking = {
              type = "adaptive";
              display = "summarized";
              effort = "xhigh";
            };
            max.thinking = {
              type = "adaptive";
              display = "summarized";
              effort = "max";
            };
          };
        };
      };
    };

    web = {
      enable = true;
      environmentFile = config.sops.secrets.opencode_web_pass.path;
    };
  };
}

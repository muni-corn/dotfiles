{ config, ... }:
{
  services.spoolman.enable = true;

  # lan and vpn only: spoolman has no login of its own
  services.caddy.virtualHosts."spools.municorn.me".extraConfig = ''
    import security_headers
    import private_only
    reverse_proxy 127.0.0.1:${toString config.services.spoolman.port}
  '';
}

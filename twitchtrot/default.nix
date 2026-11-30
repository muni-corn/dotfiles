{ config, ... }:
{
  imports = [ ./sops.nix ];

  services.caddy.virtualHosts."links.twitchtrot.horse".extraConfig = ''
    import security_headers

    reverse_proxy https://127.0.0.1:8999 {
      header_up Host {host}
      header_up X-Real-IP {remote_host}
      header_up X-Forwarded-Proto https
      header_up X-VerifiedViaNginx yes
      header_up X-VerifiedViaCaddy yes

      transport http {
        tls_insecure_skip_verify
        read_timeout 60s
        dial_timeout 60s
      }
    }

    header Content-Security-Policy "upgrade-insecure-requests"
  '';

  networking.firewall.allowedTCPPorts = [
    80
    443
  ];

  virtualisation = {
    podman = {
      enable = true;
      dockerCompat = true;
    };
    oci-containers = {
      backend = "podman";
      containers = {
        twitchtrot-linkstack = {
          autoStart = true;
          environment = {
            APP_DEBUG = "false";
            APP_ENV = "production";
            IGNITION_ENABLE_RUNNABLE_SOLUTIONS = "false";
            LOG_LEVEL = "info";
            PHP_MEMORY_LIMIT = "256M";
            UPLOAD_MAX_FILESIZE = "8M";

            # tell apache inside the container its public hostname so asset
            # urls are generated correctly when behind a reverse proxy
            HTTP_SERVER_NAME = "links.twitchtrot.horse";
            HTTPS_SERVER_NAME = "links.twitchtrot.horse";
          };
          environmentFiles = [ config.sops.secrets.twitchtrot-linkstack-env.path ];
          hostname = "twitchtrot-linkstack";

          # needed because a linkstack image update made it so the image runs as a non-root user. this only changes the container's network namespace, so munibot keeps the usual 1024 minimum. this also (almost) matches Docker's default behavior, which upstream linkstack supports (instead of podman because they're stinky like that).
          extraOptions = [ "--sysctl=net.ipv4.ip_unprivileged_port_start=80" ];

          # pinned by digest so the image can't change underneath us. with
          # `latest`, podman only pulled once, so the running version was
          # whatever happened to be current on first start. this is our own
          # build of upstream's image with the alpine packages upgraded (see
          # the Containerfile in this directory, which also explains how to
          # rebuild, push and look up the new digest to replace this one)
          image = "docker.io/musicaloft/linkstack@sha256:a682e3c205b98ee2be3044446df3e43235728e0aac172b1764545ff462d96130";
          ports = [
            "127.0.0.1:8998:80"
            "127.0.0.1:8999:443"
          ];
          serviceName = "twitchtrot-linkstack";
          volumes = [ "twitchtrot-linkstack-data:/htdocs" ];

          # Hub login
          login = {
            username = "musicaloft";
            passwordFile = "${config.sops.secrets.twitchtrot-dockerhub-key.path}";
          };
        };
      };
    };
  };
}

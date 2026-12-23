{
  config,
  lib,
  modulesPath,
  ...
}:
{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot = {
    initrd = {
      availableKernelModules = [
        "nvme"
        "xhci_pci"
        "ahci"
        "usbhid"
        "usb_storage"
        "sd_mod"
      ];
      luks.devices =
        let
          ssd = label: uuid: {
            name = label;
            value = {
              device = "/dev/disk/by-uuid/${uuid}";
              allowDiscards = true;
              bypassWorkqueues = true;
              keyFileSize = 4096;
              keyFile = "/dev/disk/by-id/usb-USB_SanDisk_3.2Gen1_0401754c8ba80f5d0839104fc3c6a98a3ba4aa9659f85cfb7b943b735f1d89e167140000000000000000000010094aedff906b1883558107133012e1-0:0";
            };
          };
        in
        builtins.listToAttrs [
          (ssd "cryptmain1" "613570b3-d525-48bb-bf87-3aadd2936ea7")
          (ssd "cryptmain2" "cc59a7e5-0dcf-4281-9b33-418131fecad4")
        ];
    };
    kernelModules = [ "kvm-amd" ];
    kernelParams = [
      "acpi_enforce_resources=lax"
      "video=DP-2:2560x1440@60"
    ];
  };

  fileSystems = {
    "/" = {
      device = "/dev/disk/by-uuid/cef72996-6b5b-4b13-bc59-4dfbc77a8307";
      fsType = "btrfs";
      options = [
        "autodefrag"
        "compress=zstd"
      ];
    };

    "/boot" = {
      device = "/dev/disk/by-uuid/FF13-ACBA";
      fsType = "vfat";
    };

    "/home" = {
      device = "/dev/disk/by-uuid/cef72996-6b5b-4b13-bc59-4dfbc77a8307";
      fsType = "btrfs";
      options = [
        "autodefrag"
        "compress=zstd"
        "subvol=home"
      ];
    };

    "/nix" = {
      device = "/dev/disk/by-uuid/cef72996-6b5b-4b13-bc59-4dfbc77a8307";
      fsType = "btrfs";
      options = [
        "autodefrag"
        "compress=zstd"
        "noatime"
        "subvol=nix"
      ];
    };
  };

  hardware.facter.reportPath = ./facter.json;

  swapDevices = [
    {
      device = "/dev/disk/by-partuuid/49585f15-1805-1345-b3f6-94cca10eb4f9";
      randomEncryption = {
        enable = true;
        allowDiscards = true;
      };
    }
  ];

  # networkmanager owns dhcp here. dhcpcd would otherwise run alongside it and
  # clear the link's dns server on carrier blips, which makes resolved fall back
  # to public resolvers. facter turns dhcp on for every detected interface, so
  # its dhcp module has to be disabled as well
  hardware.facter.detected.dhcp.enable = false;

  networking = {
    useDHCP = false;

    # disable the wireless interface, because it causes issues for some reason
    interfaces.wlp15s0.useDHCP = false;
    networkmanager.unmanaged = [ "wlp15s0" ];
  };
  systemd.network.netdevs.wlp15s0.enable = false;

  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}

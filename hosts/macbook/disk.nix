# WARNING: installing wipes this whole disk, including macOS.
{
  disko.devices.disk.main = {
    type = "disk";

    # NVMe Macs (roughly 2016 on) use /dev/nvme0n1. Older SATA/AHCI ones usually
    # show up as /dev/sda. scripts/install.sh lists the disks before it wipes one.
    device = "/dev/nvme0n1";

    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };

        # Not encrypted: a headless box can't ask for a passphrase at boot.
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}

# WARNING: installing wipes this whole disk, including macOS.
{
  disko.devices.disk.main = {
    type = "disk";

    # Right for a 2017 MacBook Pro or 12-inch MacBook. A 2017 MacBook Air has a
    # SATA-style SSD instead: use its /dev/disk/by-id/ata-... path, because
    # /dev/sda could just as easily be the installer USB stick.
    # scripts/install.sh lists the disks and their paths before it wipes one.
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

{
  nixpkgs.hostPlatform = "x86_64-linux";

  boot.initrd.availableKernelModules = [
    "ahci"
    "nvme"
    "sd_mod"
    "usb_storage"
    "usbhid"
    "xhci_pci"
  ];

  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;

  boot.loader = {
    systemd-boot = {
      enable = true;
      # Previous generations offered in the boot menu.
      configurationLimit = 20;
    };

    # Apple firmware is fussy about NVRAM writes, and T2 Macs can reject them.
    # systemd-boot also installs to the fallback path EFI/BOOT/BOOTX64.EFI, which
    # the Mac finds without a boot entry.
    efi.canTouchEfiVariables = false;
  };
}

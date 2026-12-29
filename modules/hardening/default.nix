# Extra hardening that doesn't get in the way of a desktop or libvirt.
{ config, lib, ... }:

{
  options.workstation = {
    hardening.enable = lib.mkEnableOption "extra kernel, network and Nix hardening";
  };

  config = lib.mkIf config.workstation.hardening.enable {
    # No kexec; also turns off hibernation
    security.protectKernelImage = true;

    boot.kernel.sysctl = {
      "kernel.kptr_restrict" = 2; # hide kernel addresses from root too (NixOS uses 1)
      "kernel.unprivileged_bpf_disabled" = 1; # off until reboot, not just by default
      "net.core.bpf_jit_harden" = 2;
      # Only root may attach debuggers
      "kernel.yama.ptrace_scope" = 2;

      # Ignore and never send ICMP redirects
      "net.ipv4.conf.all.accept_redirects" = 0;
      "net.ipv4.conf.default.accept_redirects" = 0;
      "net.ipv4.conf.all.secure_redirects" = 0;
      "net.ipv4.conf.default.secure_redirects" = 0;
      "net.ipv6.conf.all.accept_redirects" = 0;
      "net.ipv6.conf.default.accept_redirects" = 0;
      "net.ipv4.conf.all.send_redirects" = 0;
      "net.ipv4.conf.default.send_redirects" = 0;
    };

    boot.blacklistedKernelModules = [
      # Rarely used protocols with a history of holes
      "dccp" "sctp" "rds" "tipc"
    ];

    nix.settings.allowed-users = [ "@wheel" ];

    # A stable random MAC per Wi-Fi network
    networking.networkmanager.wifi.macAddress = "stable";

    # /tmp in RAM; Nix builds use /nix/var/nix/builds
    boot.tmp.useTmpfs = true;
  };
}

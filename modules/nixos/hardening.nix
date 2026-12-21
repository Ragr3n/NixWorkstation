# Extra hardening that doesn't get in the way of a desktop or of libvirt.
# Settings NixOS already applies (FireWire blacklisted, dmesg restricted,
# unprivileged eBPF off by default) aren't repeated here.
{ config, lib, ... }:

{
  options.workstation = {
    hardening.enable = lib.mkEnableOption "extra kernel, network and Nix hardening";
  };

  config = lib.mkIf config.workstation.hardening.enable {
    # No replacing the running kernel (kexec). Also turns off hibernation.
    security.protectKernelImage = true;

    boot.kernel.sysctl = {
      "kernel.kptr_restrict" = 2; # hide kernel addresses from root too (NixOS uses 1)
      "kernel.unprivileged_bpf_disabled" = 1; # off until reboot, not just by default
      "net.core.bpf_jit_harden" = 2;
      # Only root may attach debuggers such as gdb or strace -p to running processes.
      "kernel.yama.ptrace_scope" = 2;

      # Ignore ICMP redirects, which can reroute traffic, and never send them.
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
      # Rarely used network protocols with a history of security holes.
      "dccp" "sctp" "rds" "tipc"
    ];

    # Only admins may talk to the Nix daemon.
    nix.settings.allowed-users = [ "@wheel" ];

    # A different MAC address for each Wi-Fi network, the same each time you
    # return, so networks can't track the laptop but logins keep working.
    networking.networkmanager.wifi.macAddress = "stable";

    # /tmp in RAM, so nothing in it reaches the disk. Nix builds use
    # /nix/var/nix/builds, so they don't fill it.
    boot.tmp.useTmpfs = true;
  };
}

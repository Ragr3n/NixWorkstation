# sops-nix secrets, decrypted at boot into /run/secrets/<name>, for post-quantum age keys only
# (age1pq1…, ML-KEM-768 + X25519). Each host makes its key on its first rebuild; see README.md.
{ config, lib, pkgs, ... }:

let
  host = config.networking.hostName;
  file = ../../secrets + "/${host}.json";
  pubFile = ../../hosts + "/${host}/age.pub";
  keyFile = "/var/lib/sops-nix/key.txt";

  postQuantum = key: lib.hasPrefix "age1pq1" key;
  # Empty counts as missing: `age-keygen -y > age.pub` makes the file even when it fails.
  pubText = if builtins.pathExists pubFile then lib.trim (builtins.readFile pubFile) else "";
  pub = if pubText == "" then null else pubText;

  contents = if builtins.pathExists file then builtins.fromJSON (builtins.readFile file) else null;

  meta = if contents == null then null else contents.sops or { };
  recipients = map (k: k.recipient) (meta.age or [ ]);
  otherKinds = builtins.filter (kind: (meta.${kind} or null) != null && meta.${kind} != [ ])
    [ "pgp" "kms" "gcp_kms" "azure_kv" "hc_vault" ];

  # Only values are encrypted, marked with their type. sops-nix only hands out strings.
  entries = prefix: value:
    if builtins.isAttrs value then
      lib.concatLists (lib.mapAttrsToList (name: entries "${prefix}${name}/") value)
    else
      [ { name = lib.removeSuffix "/" prefix; inherit value; } ];
  all = if contents == null then [ ] else entries "" (removeAttrs contents [ "sops" ]);
  isString = v: builtins.isString v && (!lib.hasPrefix "ENC[" v || lib.hasSuffix ",type:str]" v);
  usable = builtins.filter (e: isString e.value) all;
  skipped = map (e: e.name) (builtins.filter (e: !isString e.value) all);
in
{
  options.workstation = {
    secrets.enable = lib.mkEnableOption "sops-nix secrets, for post-quantum keys only";
  };

  config = lib.mkIf config.workstation.secrets.enable {
    sops = {
      defaultSopsFile = lib.mkIf (contents != null) file;
      defaultSopsFormat = "json"; # so Nix can read it
      age = {
        inherit keyFile;
        generateKey = true;
        # Instead of the SSH host keys, which are X25519 only.
        sshKeyPaths = [ ];
      };
      gnupg.sshKeyPaths = [ ];

      # Every string in the file, readable by root.
      secrets = lib.listToAttrs (map (e: lib.nameValuePair e.name { }) usable);
    };

    warnings = lib.optional (skipped != [ ])
      "secrets/${host}.json: ${lib.concatStringsSep ", " skipped} aren't strings, which sops-nix can't hand out; store them as strings.";

    environment.systemPackages = [ pkgs.sops pkgs.age ];

    # sops-nix only makes the key once a secret exists, so make it here on the first rebuild.
    # The public half is world-readable, for `n-secrets`.
    system.activationScripts.sops-host-key = lib.stringAfter [ "specialfs" ] ''
      if [ ! -f ${keyFile} ]; then
        echo "making this host's secrets key, ${keyFile}"
        mkdir -p ${dirOf keyFile}
        ${pkgs.age}/bin/age-keygen -o ${keyFile} 2>/dev/null
      fi
      chmod 755 ${dirOf keyFile}
      ${pkgs.age}/bin/age-keygen -y ${keyFile} > ${dirOf keyFile}/key.pub.tmp
      chmod 644 ${dirOf keyFile}/key.pub.tmp
      mv ${dirOf keyFile}/key.pub.tmp ${dirOf keyFile}/key.pub
    '';

    assertions = [
      {
        assertion = lib.versionAtLeast pkgs.age.version "1.4";
        message = "modules/secrets: age ${pkgs.age.version} makes classical keys; the host key needs age 1.4 or later.";
      }
      {
        assertion = pub == null || postQuantum pub;
        message = "hosts/${host}/age.pub isn't a post-quantum age key (age1pq1…).";
      }
      {
        assertion = meta == null || (recipients != [ ] && builtins.all postQuantum recipients);
        message = "secrets/${host}.json can be opened by a key that isn't post-quantum; "
          + "remove it from secrets/keys/ or hosts/*/age.pub and run `n-secrets sync`.";
      }
      {
        assertion = meta == null || otherKinds == [ ];
        message = "secrets/${host}.json is also encrypted with ${lib.concatStringsSep ", " otherKinds}; use only age keys.";
      }
      {
        assertion = meta == null || pub == null || builtins.elem pub recipients;
        message = "secrets/${host}.json isn't encrypted for this host's key; run `n-secrets sync`.";
      }
    ];
  };
}

# Secrets with sops-nix, decrypted at boot into /run/secrets/<name>. They're
# encrypted only for post-quantum keys: age's hybrid ML-KEM-768 + X25519
# (age1pq1… public keys), which stays safe as long as either one holds.
#
# Each host makes its own key, /var/lib/sops-nix/key.txt, on its first rebuild
# with this on, and publishes the public half as key.pub. Each person who edits
# secrets keeps their key in ~/.config/sops/age/keys.txt and its public key in
# secrets/keys/<user>.pub. `nix run .#secrets` saves this host's public key to
# hosts/<name>/age.pub, writes .sops.yaml, and opens secrets/<host>.json; every
# string in it becomes a secret. See README.md.
#
# Every rebuild checks the host's secrets file: only post-quantum age keys may
# open it, and no other kind (PGP, cloud key services).
{ config, lib, pkgs, ... }:

let
  host = config.networking.hostName;
  file = ../../secrets + "/${host}.json";
  pubFile = ../../hosts + "/${host}/age.pub";
  keyFile = "/var/lib/sops-nix/key.txt";

  postQuantum = key: lib.hasPrefix "age1pq1" key;
  # Empty counts as not saved yet: `age-keygen -y … > age.pub` makes the file
  # even when it fails.
  pubText = if builtins.pathExists pubFile then lib.trim (builtins.readFile pubFile) else "";
  pub = if pubText == "" then null else pubText;

  contents = if builtins.pathExists file then builtins.fromJSON (builtins.readFile file) else null;

  # The file's sops section names every key that can open it.
  meta = if contents == null then null else contents.sops or { };
  recipients = map (k: k.recipient) (meta.age or [ ]);
  otherKinds = builtins.filter (kind: (meta.${kind} or null) != null && meta.${kind} != [ ])
    [ "pgp" "kms" "gcp_kms" "azure_kv" "hc_vault" ];

  # The secrets' names are plain text; only values are encrypted, each marked
  # with its type, as in ENC[AES256_GCM,data:…,type:str]. sops-nix can only
  # hand out strings, reached through objects ("a/b" for {"a":{"b":…}}).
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
      defaultSopsFormat = "json"; # instead of YAML, so Nix can read it
      age = {
        inherit keyFile;
        # Made with age-keygen, which makes post-quantum keys (assertion below).
        generateKey = true;
        # Instead of the SSH host keys whenever SSH is on: they're X25519 only.
        sshKeyPaths = [ ];
      };
      gnupg.sshKeyPaths = [ ];

      # Every string in the file, readable by root at /run/secrets/<name>. Set
      # sops.secrets.<name> in the host for another owner or path.
      secrets = lib.listToAttrs (map (e: lib.nameValuePair e.name { }) usable);
    };

    warnings = lib.optional (skipped != [ ])
      "secrets/${host}.json: ${lib.concatStringsSep ", " skipped} aren't strings, which sops-nix can't hand out; store them as strings.";

    environment.systemPackages = [ pkgs.sops pkgs.age ];

    # sops-nix only makes the key once a secret is declared, but a secret needs
    # the key first; this makes it on the first rebuild either way, with the
    # command sops-nix uses, so whichever runs first, the other leaves it. The
    # public half goes next to it, readable by `nix run .#secrets` without sudo;
    # the key itself stays readable by root only.
    system.activationScripts.sops-host-key = lib.stringAfter [ "specialfs" ] ''
      if [ ! -f ${keyFile} ]; then
        echo "making this host's secrets key, ${keyFile}"
        mkdir -p ${dirOf keyFile}
        ${pkgs.age}/bin/age-keygen -o ${keyFile} 2>/dev/null # 0600, post-quantum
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
          + "remove it from secrets/keys/ or hosts/*/age.pub and run `nix run .#secrets -- sync`.";
      }
      {
        assertion = meta == null || otherKinds == [ ];
        message = "secrets/${host}.json is also encrypted with ${lib.concatStringsSep ", " otherKinds}; use only age keys.";
      }
      {
        assertion = meta == null || pub == null || builtins.elem pub recipients;
        message = "secrets/${host}.json isn't encrypted for this host's key; run `nix run .#secrets -- sync`.";
      }
    ];
  };
}

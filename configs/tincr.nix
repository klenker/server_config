{ config, ... }: let
  # tincr mesh: spezi + udo (both behind NAT) connect out to marika,
  # a public relay VM. marika runs tincd from the .deb (not this
  # module); it is listed in hosts so the others can reach it.
  # tincd is built from source via the tincr flake (pinned here).
  # The module needs systemd-networkd for the TUN device; it sets
  # networking.useNetworkd = true (mkDefault). NetworkManager keeps
  # managing the other interfaces, networkd only the tinc-mesh one.
  tincr = builtins.getFlake "github:tincr/tincr/ed705ea85e9c2136ab372af0754dac9d6c4aff1f";

  quirks.spezi.ipv4addr = "10.21.0.1";
  quirks.udo.ipv4addr = "10.21.0.2";

  cfg = quirks.${config.networking.hostName};
in {
  imports = [ tincr.nixosModules.tincr ];

  services.tincr = {
    # Default build targets x86-64-v3 (AVX2) and SIGILLs on the
    # pre-Haswell CPUs of spezi/udo; compat drops that floor.
    package = tincr.packages.x86_64-linux.tincd-compat;

    networks.mesh = {
      nodeName = config.networking.hostName;
      # The module does not generate keys. On the machine holding
      # ~/Sync/secrets, run once per host:
      #   install -d -m 0700 ~/Sync/secrets/<host>/tincr
      #   nix shell github:tincr/tincr#tincd-compat -c bash -c \
      #     'tinc -c ~/Sync/secrets/<host>/tincr generate-ed25519-keys'
      # deploy.sh rsyncs the key to /etc/panda/secrets/tincr/.
      # Put the printed public key into hosts below.
      ed25519PrivateKeyFile = "/etc/panda/secrets/tincr/ed25519_key.priv";
      addresses = [ "${cfg.ipv4addr}/24" ];
      connectTo = [ "marika" ];
      openFirewall = true;
      hosts = {
        spezi = ''
          Subnet = 10.21.0.1/32
          Ed25519PublicKey = mVzh1dQ/So2+5iyqlGuRmvDm5DkFjwbSSeECx/4lD3M
        '';
        udo = ''
          Subnet = 10.21.0.2/32
        '';
        marika = ''
          Address = 92.5.137.67
          Subnet = 10.21.0.3/32
          Ed25519PublicKey = TwP+P38yoXndxe8ac26FsQLd8QMO3Mb029846xGKu1G
        '';
      };
    };
  };

  # provides the `tinc` admin command (invite, dump nodes, ...)
  environment.systemPackages = [ config.services.tincr.package ];
}

# Same environment as tt-support-tools/precheck/default.nix (KLayout 0.30.8 +
# Magic 8.3.568), but both nixpkgs tarballs are pinned by sha256. Without the
# hash, fetchTarball always re-resolves the URL (network, ~116 MB into
# ~/.cache/nix); with it, nix uses the store path /nix/store/<hash>-source if
# it exists and never touches the network. Hashes were obtained with
#   nix-prefetch-url --unpack --name source <url>
# Keep the two commits identical to precheck/default.nix.
{ pkgs ? import (fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/cee01fe2c16da2d972b56c595d96b53fdd8ecc3f.tar.gz";
    sha256 = "0xjnd438p9qwgahmjwxjff90d5lqw2icilr1y3sf176m3y4zkn9b";
  }) { }
,
}:

let
  # KLayout 0.30.8 is required by the gf180mcu rule-framework DRC deck;
  # Magic comes from the base nixpkgs above.
  klayoutPkgs = import
    (fetchTarball {
      url = "https://github.com/NixOS/nixpkgs/archive/ffa10e26ae11d676b2db836259889f1f571cb14f.tar.gz";
      sha256 = "01rp24h2f8lzsdwaz9i9cv7ry8iy7masmdl98ccvvyydqiqrzxa1";
    })
    { };
in
pkgs.mkShell {
  buildInputs = [
    klayoutPkgs.klayout
    pkgs.magic-vlsi
  ];
}

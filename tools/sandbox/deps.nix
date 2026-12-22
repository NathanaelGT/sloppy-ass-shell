let
  pkgs = (builtins.getFlake "nixpkgs").legacyPackages.${builtins.currentSystem};
  python = pkgs.python3.withPackages (p: [ p.pygobject3 p.python-dbusmock p.pywayland ]);
  protocols = pkgs.runCommand "sandbox-protocols" { nativeBuildInputs = [ pkgs.pkg-config pkgs.wayland-scanner ]; } ''
    mkdir -p $out/protocols
    cd $out/protocols
    ${python}/bin/python -m pywayland.scanner -o qs_protocols -i \
      ${pkgs.wayland-scanner}/share/wayland/wayland.xml \
      ${pkgs.wlr-protocols}/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml
  '';
in
pkgs.symlinkJoin {
  name = "quickshell-sandbox-deps";
  paths = [ pkgs.bubblewrap pkgs.imagemagick pkgs.labwc protocols python ];
}

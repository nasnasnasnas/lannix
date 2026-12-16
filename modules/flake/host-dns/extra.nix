{...}: let
  privateRecords = map (name: {
    inherit name;
    type = "A";
    content = "10.177.177.117";
  }) ["request" "test"];
in {
  # Public data only: this manifest is stored in the Nix store.
  flake.dnsRecords = {
    "nea.rip" = privateRecords;
    "szpunar.cloud" = privateRecords ++ map (name: {
      inherit name;
      type = "CNAME";
      content = "kickass-flounder.pikapod.net";
    }) ["budget" "kickass-geese"];
  };
}

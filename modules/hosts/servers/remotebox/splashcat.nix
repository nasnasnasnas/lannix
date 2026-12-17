{...}: {
  flake.modules.nixos.remotebox = {...}: {
    postgres-puppy.databases = ["splashcat"];
    systemd.services.remotebox-splashcat = {
      requires = ["postgres-puppy.service"];
      after = ["postgres-puppy.service"];
    };
    server-observability.dockerLogContainers = [
      "splashcat-renderer"
      "splashcat-web"
      "splashcat-worker"
    ];
    backup.rsyncNet = {
      excludePatterns = ["/home/magicbox/data/splashcat/redis"];
      postgresqlDatabases = [
        {name = "splashcat"; username = "postgres"; format = "custom";}
      ];
    };
  };
}

{
  flake.modules.nixos.nea-desktop = {
    # PlayStation controller touchpads do not move the mouse. Games read them
    # through hidraw or evdev, which this leaves alone.
    services.udev.extraRules = ''
      ACTION!="remove", SUBSYSTEM=="input", KERNEL=="event*", ATTRS{id/vendor}=="054c", ATTRS{name}=="*Touchpad", ENV{LIBINPUT_IGNORE_DEVICE}="1"
    '';
  };
}

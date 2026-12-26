<img src="nvidia_driver/icon.png" width="96" align="right" alt="A graphics card">

# NVIDIA driver for Home Assistant OS (unofficial)

Home Assistant OS comes without an NVIDIA driver, so apps cannot use an NVIDIA card in the box.
This app (add-on) builds the driver on your own box, loads it, and lets other apps use the card.
For example, Frigate can then decode the camera pictures on it.

**Experimental.** So far it has run on one real box with a Maxwell card, and in a virtual machine.
Make a backup of Home Assistant before you try it.

## What you need

- Home Assistant OS on a normal PC (`amd64`)
- A Maxwell, Pascal or Volta card, for example a GeForce GTX 750 Ti, GTX 1060 or Quadro P400.
  [Here is the list.](nvidia_driver/DOCS.md#cards)
- 6 GB of free disk space. The app keeps about 1.5 GB, the rest is only needed while it builds the driver.

Older cards (for example the GT 710) and newer ones (GTX 16 series, RTX) do not work with it.

## Install

[![Add this repository to Home Assistant](https://my.home-assistant.io/badges/supervisor_add_addon_repository.svg)](https://my.home-assistant.io/redirect/supervisor_add_addon_repository/?repository_url=https%3A%2F%2Fgithub.com%2Fsajeeshvishnu%2Fha-nvidia-driver)

1. Press the button. Or go to **Settings > Apps > Install app**, choose **Repositories** in the menu at the
   top right, and add `https://github.com/sajeeshvishnu/ha-nvidia-driver`.
2. Install **NVIDIA Driver**. Your box puts it together itself, which takes some minutes.
3. Follow the [guide](nvidia_driver/DOCS.md).

## Is it safe?

The app needs full rights on your box, because it loads a driver into the running system. Home Assistant
therefore shows its lowest security rating for it. The program is short: the script
[run.sh](nvidia_driver/run.sh) and a few small files next to it. Please read it first, or ask someone you
trust to do that.

- The driver comes directly from NVIDIA, is checked against a fixed checksum, and stays unmodified.
- Nothing in Home Assistant OS itself is changed. Uninstall the app and restart the box, and the driver
  is gone.
- If the box goes down within an hour after the driver was loaded, the driver stays off at the next boot.

## Road map

This app is meant to fill the gap until Home Assistant OS supports NVIDIA cards itself.

1. **Experimental** (now): it works, but few people have tried it.
2. **Stable** (version 1.0), when all of this is true:
   - it runs on three different cards, in real boxes of different people
   - it came through two updates of Home Assistant OS by itself on a real box
   - no crash was reported for 30 days
3. **Deprecated**, when Home Assistant OS brings its own NVIDIA driver. Then please switch to that one.

You can help with step 2: [open an issue](https://github.com/sajeeshvishnu/ha-nvidia-driver/issues) and
write if it works for you. Name your card and your Home Assistant OS version. If something fails, add the
log of the app, and remove private details from it first.

## License

The files in this repository are under the [MIT license](LICENSE). They do not contain NVIDIA's driver.
Your box downloads it from NVIDIA, under the
[NVIDIA driver license](https://www.nvidia.com/en-us/drivers/nvidia-license/).

This project is not connected with NVIDIA or Home Assistant, and they do not support it. The names belong
to their owners.

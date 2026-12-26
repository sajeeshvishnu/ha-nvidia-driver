# NVIDIA Driver

Loads NVIDIA driver 580 into Home Assistant OS, so other apps can use the graphics card.

This app is experimental and unofficial. NVIDIA and Home Assistant do not support it. Tested with
Supervisor 2026.12.4: on a real box with Home Assistant OS 18.4 and a Maxwell card, and in a virtual
machine with 18.4 and 19.0.rc1. Make a backup before you start.

## Cards

The app is for Maxwell, Pascal and Volta cards. Driver 580 is the last one that supports them:

- GeForce GTX 745, 750, 750 Ti, 950 to 980 Ti, 1050 to 1080 Ti
- GeForce GT 1010, GT 1030
- Quadro K620, K1200, K2200, all Quadro with M or P in the number (for example M2000, P400)
- Tesla M4, M40, M60, P4, P40, P100, V100, and the TITAN X, Xp and V

Older cards (for example the GT 710) need an older driver. Newer cards (GTX 16 series, RTX) need parts
that this app does not have. With such a card the app stops at once and says so in its log.

Pascal cards can decode H.264 and H.265 video, most Maxwell cards only H.264. The small MX chips in laptops
cannot decode video at all, so the app stops with them.
[NVIDIA has a table for all cards.](https://developer.nvidia.com/video-encode-decode-support-matrix)

## Start it

1. On the **Info** page, turn off **Protection mode**. Loading a driver is not possible with it.
2. Press **Start** and open the **Log** page.
3. The first start takes some minutes: the app builds the driver for your Home Assistant OS version.
   It needs internet for that, and 4 GB of free disk space while it builds.
4. The log shows the name of your card and then the word **Ready**.
5. Only when this worked: turn on **Start on boot**. Leave **Watchdog** off: if a build fails, it
   would start the same build again and again.

A screen connected to the NVIDIA card may go dark while the driver is loaded.

## See what the card is doing

The log of this app gets a new line every 2 minutes, for example:

```
GeForce GTX 1060 is idle: video decoder 0 %, computing 0 %, memory 0 MiB of 6144 MiB, 44 °C
GeForce GTX 1060 is in use: video decoder 9 %, computing 3 %, memory 199 MiB of 6144 MiB, 46 °C
```

"In use" means that an app has work on the card. Decoding camera pictures shows up as "video decoder".

## Use the card in Frigate

The card can decode the camera pictures, which takes work off the processor. Finding objects on an NVIDIA
card needs a special Frigate version (`-tensorrt`) that is not available as an app.

If the box also has Intel graphics, look into the Frigate log first. If it says
`Automatically detected vaapi`, the Intel graphics already does this job, and you may not need the card.

1. Use the app **Frigate (Full Access)** and turn off its **Protection mode**.
2. Put these lines into the Frigate configuration:

   ```yaml
   environment_vars:
     LD_LIBRARY_PATH: /media/nvidia
   ffmpeg:
     hwaccel_args: -hwaccel auto
   ```

3. Add `ccab4aaf_frigate-fa` to the option `restart_apps` of this app.
4. Restart Frigate.

Frigate then decodes the camera pictures on the card. While the card is not available, it takes the
Intel graphics, and without that the processor. It chooses each time a camera starts. Do not use
`preset-nvidia` here: with it the cameras have no picture when the driver is not loaded, for example
right after a Home Assistant OS update.

If the box also has Intel graphics, add the line `LIBVA_DRIVER_NAME: i965` under `environment_vars`. With
Intel's newer driver, this way of decoding took more work in our test than the processor alone. The older
driver `i965` needed less than half of that. Leave the line out if the Intel graphics is too new for `i965`.

With these lines, the page **System metrics** in Frigate shows no graphics card. Look into the log of
this app instead.

To go back, remove all of this and restart Frigate.

## After a Home Assistant OS update

Nothing to do. The app sees the new version and builds a new driver by itself. Home Assistant runs
as usual meanwhile. When the driver is ready, the app restarts the apps in its option `restart_apps`
once, so they find the card.

A big new OS version can bring a kernel that does not fit this app yet. Then the log says why,
the card stays off, and everything else runs as usual.

## If the box goes down

If the box goes down within an hour after the driver was loaded, by a crash or a power cut, the
driver stays off at the next boot. So a faulty driver cannot restart the box again and again.
Home Assistant shows a notice that the app did not start. To try again, start the app by hand,
10 minutes or more after the boot.

## Backups

Leave this app out of your backups. It adds about 260 MB to each one, and nothing in it needs saving.

## For other apps

Another app can use the card if it has `full_access` and its Protection mode is off. The NVIDIA libraries
in the right version are in `/media/nvidia`: CUDA (`libcuda`), video decoding (`libnvcuvid`) and
`libnvidia-ml`. So far only Frigate was tested.

## Remove it

Uninstall the app and restart the whole box. The driver is only in memory, so it is gone then.
You can delete the folder `nvidia` in the media folder.

## Questions and problems

[Open an issue on GitHub.](https://github.com/sajeeshvishnu/ha-nvidia-driver/issues) Name your card and your
Home Assistant OS version, and add the log of this app. Remove private details from the log first.

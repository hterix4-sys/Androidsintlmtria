# LD9 Lite

Portable optimizer and Android debloat helper for official LDPlayer 9 on Windows. It does not patch or redistribute LDPlayer binaries.

## What it does

- Detects the official `ldconsole.exe` and lists existing instances.
- Starts and closes selected instances.
- Scans installed Android packages (system and user apps) in a running instance.
- Lets you manually disable selected **system packages** with Android's `pm disable-user --user 0`. It does not automatically remove packages. Disabled packages can be re-enabled from the same screen.
- Offers an optional Android UI animation profile. Original values are saved per instance and can be restored.
- Offers Android cache trimming, with a confirmation because apps may need to rebuild caches.
- Saves recovery data in `%LOCALAPPDATA%\LD9Lite\Backups`.

## Important safety notes

- **Do not disable random system packages.** The list is not a verified bloatware list: package names vary by LDPlayer build, Android version, region and installed apps. A package that looks unnecessary may be required by the launcher, Google services, input, networking or a game. Research each package before disabling it.
- The tool only enables/disables Android system packages; it does not uninstall APKs, remove LDPlayer files, delete instances, or change Windows services, scheduled tasks, startup entries or telemetry.
- The app list scan requires the target instance to be running and ADB access through `ldconsole`.
- Disabling Android UI animations only changes interface transitions; it does not increase game FPS.
- Cache trimming can make the next launch of some apps slower.
- The optional CPU/RAM preset was removed from the main workflow because it duplicates LDPlayer's own settings. Set CPU/RAM in LDPlayer itself.
- For multi-instance performance, LDPlayer's own Multi-instance Optimization offers FPS reduction and memory optimization. Lower FPS generally reduces CPU/GPU load; choose a value appropriate to the game.

## Recommended safe workflow

1. Start the instance and open **Android debloat**.
2. Scan packages. Review names individually; do not assume every package marked "Review" is safe to disable.
3. Disable only packages you have positively identified as unnecessary.
4. If something breaks, select the disabled package and press **Enable selected**, then restart the instance.
5. Try lower FPS and Memory Optimization in LDMultiplayer for multiple simultaneous instances.

## Run

1. Install the official LDPlayer 9.
2. Download this repository as ZIP and extract it.
3. Run `Iniciar-LD9-Lite.bat`.
4. No extra libraries are required. The app uses Windows PowerShell 5.1 and Windows Forms.

## References

- [Official LDPlayer command-line interface](https://www.ldplayer.net/support/introduction-to-ldplayer-command-line-interface.html)
- [Official LDPlayer multi-instance guide and optimization settings](https://www.ldplayer.net/support/introduction-to-ldmultiplayer.html)

LD9 Lite is an independent community utility and is not affiliated with LDPlayer.

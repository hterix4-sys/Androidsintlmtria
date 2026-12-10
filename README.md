# LD9 Lite

Portable LDPlayer 9 multi-instance helper and conservative Android cleanup tool for Windows. It uses the official LDPlayer installation and does not patch or redistribute LDPlayer binaries.

## Features

- Detects LDPlayer through the valid `dnconsole.exe` or `ldconsole.exe` (empty executable files are ignored).
- Lists, starts and closes emulator instances.
- Scans installed Android packages in a running instance.
- **Safe cleanup profile:** disables only a short exact-match list of optional media apps when present: AOSP Gallery, Google Photos, Music, Google Music, Google Videos, Video Editor, Live Wallpapers and basic screensaver. These are disabled for Android user 0, not deleted from the system image.
- Stops each recognized optional app before disabling it.
- Disables Android UI animations and saves the original values per instance.
- **Restore selected instance:** re-enables apps disabled by the optimization profile and restores backed-up animation values.
- **Optimize all running instances:** applies the safe cleanup and animation profile only to instances currently running.
- **Multi-instance CPU/RAM profile:** sends LDPlayer's `modify` command to set all configured instances to 2 CPU cores and 3072 MB RAM. Instances must be restarted for the settings to take effect.
- Keeps recovery data in `%LOCALAPPDATA%\LD9Lite\Backups`.

## Important limitations

- The safe cleanup list is deliberately conservative. It does not blindly disable unknown packages or Android/Google/LDPlayer core services.
- Package names containing words such as ads, analytics, telemetry, feedback or tracking are flagged for review during scanning, but are **not automatically disabled**. Package names alone cannot prove that a component is unnecessary; broad matching can break Google Play, sign-in, networking or games. The exact package list for a specific LDPlayer build should be reviewed before adding more automatic rules.
- Disabling optional apps may reduce background activity or clutter, but does not guarantee a measurable FPS or RAM improvement. The largest multi-instance gains usually come from lowering per-instance FPS/resolution and using LDPlayer's Memory Optimization in LDMultiplayer.
- The 2-core / 3072 MB profile is applied to every configured instance, even stopped instances. Do not run more instances than the host PC's CPU and physical RAM can support. This profile changes allocation; it does not create additional physical resources.
- The app does not remove Windows services, Windows telemetry, scheduled tasks, startup entries, LDPlayer updater files, ads served inside third-party games, or system APK files.
- No app or service is deleted from the Android system image. Optional packages are disabled for user 0 and can be re-enabled using the restore button.
- Changes to CPU/RAM require restarting the affected instances. The tool does not restart them automatically.
- Android ADB access must be enabled in LDPlayer and the target instance must be running for package cleanup.

## Recommended workflow

1. Start the instances you want to clean.
2. Open **Optimization** and choose **Optimize all running instances**.
3. If desired, use **Set all: 2 CPU / 3072 MB**. Restart instances afterward.
4. In LDMultiplayer, enable Memory Optimization and lower background-instance FPS.
5. If a game or app stops working, select the affected instance and choose **Restore selected instance**.

## Run

1. Install official LDPlayer 9.
2. Download this repository as ZIP and extract it.
3. Run `Iniciar-LD9-Lite.bat`.
4. Requires Windows PowerShell 5.1 and Windows Forms; no extra libraries.

## References

- [Official LDPlayer command-line interface](https://www.ldplayer.net/support/introduction-to-ldplayer-command-line-interface.html)
- [Official LDPlayer multi-instance guide and optimization settings](https://www.ldplayer.net/support/introduction-to-ldmultiplayer.html)
- [Official CPU/RAM recommendations for multi-instance use](https://es.ldplayer.net/support/169.html)

LD9 Lite is an independent community utility and is not affiliated with LDPlayer.

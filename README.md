# MySEQ

One download with both parts of MySEQ, a map viewer for EverQuest on Windows:

- The [server](https://github.com/Bishop-Software/myseqserver) reads the running game.
- The [client](https://github.com/Bishop-Software/myseqclient) draws the map and shows spawns, ground items and timers.

This repository only combines their latest releases. The source code, documentation and issues are in those two repositories.

## Install

You need 64-bit Windows 10 or 11.

1. Download `MySEQ-Setup-<date>.exe` from [Releases](https://github.com/Bishop-Software/myseq-release/releases) and run it. It is not signed, so Windows may warn about it: choose **More info > Run anyway**.
2. Follow the wizard. If the .NET 11 Desktop Runtime or the Visual C++ Redistributable is missing, it downloads and installs it from Microsoft.
3. Start EverQuest, then start **MySEQ server** from the Start menu. It asks for administrator rights, which it needs to read the game's memory.
4. Start **MySEQ** and choose **File > Connect**.

The default folder is `C:\MySEQ`. `Program Files` does not work, because both programs save their settings in their own folder. `VERSIONS.txt` in that folder lists the client and server versions.

### Install from the zip

Install these first:

- [.NET 11 Desktop Runtime (x64)](https://aka.ms/dotnet/11.0/windowsdesktop-runtime-win-x64.exe), for the client
- [Visual C++ Redistributable (x64)](https://aka.ms/vc14/vc_redist.x64.exe), for the server

Then download `MySEQ-<date>.zip`. To avoid warnings about the programs, right-click the zip, choose **Properties**, tick **Unblock** and choose **OK**. Extract it to a folder you can write to, such as `C:\`. Everything is in a `MySEQ` folder.

## Upgrade

Run the new installer and choose the same folder. It closes both programs if they are running, and:

- keeps `myseqserver.ini`. After an EverQuest patch, run the server's **Offset Finder** to update it.
- replaces `offsets.ini`. If you edited it, your version is saved as `offsets.ini.bak`.
- updates the files in `cfg` and `maps/default.txt`, except those you edited. If your folder came from the zip, it keeps all of them the first time, because it cannot tell which ones you edited. To get the new version of a file, delete yours and run the installer again.
- does not touch your `config.ini`, filters, timers and other maps.

Uninstalling leaves your settings, `myseqserver.ini`, `cfg` and `maps` in the folder.

**With the zip:** close both programs first. Closing the server's window only hides it: choose **Exit** in the window or in the menu of its icon in the notification area. Extracting over an old folder replaces the files in the download, including `myseqserver.ini`, `offsets.ini`, `maps/default.txt` and the files in `cfg`. Back up any of these that you edited. Your `config.ini`, filters, timers and other maps are kept.

## Make a release

Run the **Release** workflow from the Actions tab. Without **publish** it only builds the zip and the installer, tests the installer and attaches both to the run. With **publish** it creates a release, unless the same client and server versions are already published.

To build the zip yourself, download both release zips and run:

```
python build.py <client zip> <client tag> <server zip> <server tag> <output zip>
```

To build the installer from that zip, install [Inno Setup 6](https://jrsoftware.org/isinfo.php) on Windows and run:

```
python build_installer.py <zip> <version> <output folder>
```

## License

GPL-3.0. The licenses of both programs are in the download.

# MySEQ

One download with both parts of MySEQ, a map viewer for EverQuest on Windows:

- The [server](https://github.com/Bishop-Software/myseqserver) reads the running game.
- The [client](https://github.com/Bishop-Software/myseqclient) draws the map and shows spawns, ground items and timers.

This repository only combines their latest releases. The source code, documentation and issues are in those two repositories.

## Install

You need 64-bit Windows 10 or 11.

1. Download `MySEQ-Setup-<date>.exe` from [Releases](https://github.com/Bishop-Software/myseq-release/releases) and run it. It is not signed, so Windows may warn about it: choose **More info > Run anyway**.
2. Follow the wizard. If the .NET 11 Desktop Runtime or the Visual C++ Redistributable is missing, it downloads and installs it from Microsoft. Windows asks for administrator rights only for these.
3. Start EverQuest, then start **MySEQ Server** from the Start menu. It asks for administrator rights, which it needs to read the game's memory.
4. The first time, the server opens its **Offset Finder**. Run **Scan Primary** and **Scan Secondary** to find where the game keeps its data. The client gets no game data until both are done.
5. Start **MySEQ Client** and choose **File > Connect**.

The default folder is `%LOCALAPPDATA%\Programs\MySEQ`, for your Windows account only. To open it, choose **MySEQ folder** in the Start menu. You can choose another folder, but not `Program Files`, because the server saves `myseqserver.ini` in its own folder. `VERSIONS.txt` in the folder lists the client and server versions.

### Install from the zip

Install these first:

- [.NET 11 Desktop Runtime (x64)](https://aka.ms/dotnet/11.0/windowsdesktop-runtime-win-x64.exe), for the client
- [Visual C++ Redistributable (x64)](https://aka.ms/vc14/vc_redist.x64.exe), for the server

Then download `MySEQ-<date>.zip`. To avoid warnings about the programs, right-click the zip, choose **Properties**, tick **Unblock** and choose **OK**. Extract it to a folder you can write to, such as `C:\`. Everything is in a `MySEQ` folder.

## Upgrade

Exit the server first. Closing its window only hides it: choose **Exit** in the window or in the menu of its icon in the notification area. Then run the new installer and choose the folder that MySEQ is in, such as `C:\MySEQ` if you used the zip. It closes the client if it is running, and:

- keeps `myseqserver.ini`. After an EverQuest patch, run both scans in the server's **Offset Finder** to update it.
- replaces `patterns.ini`, the patterns that the Offset Finder searches for. If you edited it, your version is saved as `patterns.ini.bak`. With server 3.1.0 and older, this file is called `offsets.ini`.
- updates the files in `cfg` and `maps/default.txt`, except those you edited. If your folder came from the zip, it keeps all of them the first time, because it cannot tell which ones you edited. To get the new version of a file, delete yours and run the installer again.
- removes `MySEQ.exe` and `MySEQ.server.exe` if the new version has `client.exe` and `server.exe` instead.
- does not touch your settings, filters, timers and other maps.

Uninstalling leaves your settings, `myseqserver.ini`, `cfg` and `maps` in the folder.

**With the zip:** close both programs first. If the old folder has `MySEQ.exe` and `MySEQ.server.exe`, and the new version has `client.exe` and `server.exe`, delete the old ones and change your shortcuts. Extracting over an old folder replaces the files in the download, including `patterns.ini` (or `offsets.ini`), `maps/default.txt` and the files in `cfg`. Back up any of these that you edited. Your `myseqserver.ini`, settings, filters, timers and other maps are kept.

## Make a release

Changes go to `main` through a pull request, which builds the zip and tests the installer. Merging does not publish anything.

To publish, run the **Release** workflow on `main` from the Actions tab. Without **publish** it only builds the zip and the installer, tests the installer and attaches both to the run. With **publish** it creates a release, unless the same client and server versions are already published.

To build the zip yourself, download both release zips and run:

```
python build.py <client zip> <client tag> <server zip> <server tag> <output zip>
```

To build the installer from that zip, install [Inno Setup 6](https://jrsoftware.org/isinfo.php) on Windows and run:

```
python build_installer.py <zip> <version> <output folder>
```

## License

GPL-3.0, for this repository and both programs. The license is in the download.

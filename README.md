# MySEQ

One download with both parts of MySEQ, a map viewer for EverQuest on Windows:

- The [server](https://github.com/Bishop-Software/myseqserver) reads the running game.
- The [client](https://github.com/Bishop-Software/myseqclient) draws the map and shows spawns, ground items and timers.

This repository only combines their latest releases. The source code, documentation and issues are in those two repositories.

## Install

You need 64-bit Windows 10 or 11 with:

- [.NET 11 Desktop Runtime (x64)](https://aka.ms/dotnet/11.0/windowsdesktop-runtime-win-x64.exe), for the client
- [Visual C++ Redistributable (x64)](https://aka.ms/vc14/vc_redist.x64.exe), for the server

1. Download `MySEQ-<date>.zip` from [Releases](https://github.com/Bishop-Software/myseq-release/releases).
2. The programs are not signed, so Windows may warn about them. To avoid that, right-click the zip, choose **Properties**, tick **Unblock** and choose **OK**.
3. Extract it to a folder you can write to, such as `C:\`. Do not use `Program Files`. Everything is in a `MySEQ` folder.
4. Start EverQuest, then run `MySEQ.server.exe`. It asks for administrator rights, which it needs to read the game's memory.
5. Run `MySEQ.exe` and choose **File > Connect**.

`VERSIONS.txt` lists the client and server versions in the download.

## Upgrade

Close both programs first. Closing the server's window only hides it: choose **Exit** in the window or in the menu of its icon in the notification area.

Extracting over an old folder replaces the files in the download, including `myseqserver.ini`, `offsets.ini`, `maps/default.txt` and the files in `cfg`. Back up any of these that you edited. Your `config.ini`, filters, timers and other maps are kept.

## Make a release

Run the **Release** workflow from the Actions tab. Without **publish** it only builds the zip and attaches it to the run. With **publish** it creates a release, unless the same client and server versions are already published.

To build the zip yourself, download both release zips and run:

```
python build.py <client zip> <client tag> <server zip> <server tag> <output zip>
```

## License

GPL-3.0. The licenses of both programs are in the download.

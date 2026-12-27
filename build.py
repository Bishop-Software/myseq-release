"""Combine a MySEQ client zip and a MySEQ server zip into one download.

Usage: build.py CLIENT_ZIP CLIENT_TAG SERVER_ZIP SERVER_TAG OUTPUT_ZIP
"""
import re
import sys
import zipfile
from pathlib import Path, PurePosixPath

FOLDER = "MySEQ"
CLIENT_REPO = "https://github.com/Bishop-Software/myseqclient"
SERVER_REPO = "https://github.com/Bishop-Software/myseqserver"

# The user's own settings and offsets. Shipping them would overwrite them on an
# upgrade. Server 3.0.3 and older still include them.
LEFT_OUT = {"config.ini", "myseqserver.ini"}

# Each file with the name it had up to client 3.0.0 and server 3.1.0
REQUIRED = {
    "client.exe": "myseq.exe",
    "server.exe": "myseq.server.exe",
    "patterns.ini": "offsets.ini",  # what the server's Offset Finder searches for
}


def versions_text(client_tag, server_tag):
    return (
        f"MySEQ client {client_tag}\r\n{CLIENT_REPO}/releases/tag/{client_tag}\r\n\r\n"
        f"MySEQ server {server_tag}\r\n{SERVER_REPO}/releases/tag/{server_tag}\r\n\r\n"
        "The source code of each version is on the same page.\r\n"
    )


def license_words(data):
    """The text without the differences between copies: line breaks and web addresses."""
    return re.sub(rb"<https?://[^>]*>", b"", data).split()


def combine(client_zip, client_tag, server_zip, server_tag, output):
    files = {}  # lower-case path (Windows ignores case) -> (entry, contents)
    for path, tag in ((client_zip, client_tag), (server_zip, server_tag)):
        if tag.removeprefix("v") not in Path(path).name:
            raise ValueError(f"{Path(path).name} is not version {tag}")
        with zipfile.ZipFile(path) as source:
            for entry in source.infolist():
                name = PurePosixPath(entry.filename)
                if entry.is_dir() or entry.filename.lower() in LEFT_OUT:
                    continue
                if name.is_absolute() or ".." in name.parts or ":" in entry.filename:
                    raise ValueError(f"unsafe path in {path}: {entry.filename}")
                key = str(name).lower()
                if key in files or key == "versions.txt":
                    raise ValueError(f"file name appears twice: {entry.filename}")
                files[key] = (entry, source.read(entry))

    # Both programs come with the GPL: LICENSE.txt (client) and LICENSE (server)
    if {"license", "license.txt"} <= files.keys():
        if license_words(files["license"][1]) == license_words(files["license.txt"][1]):
            del files["license"]

    missing = [new for new, old in REQUIRED.items() if new not in files and old not in files]
    if missing:
        raise ValueError(f"missing from the downloads: {', '.join(missing)}")

    Path(output).parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as target:
        for _, (entry, data) in sorted(files.items()):
            info = zipfile.ZipInfo(f"{FOLDER}/{entry.filename}", entry.date_time)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            target.writestr(info, data)
        target.writestr(f"{FOLDER}/VERSIONS.txt", versions_text(client_tag, server_tag))
    return len(files) + 1


if __name__ == "__main__":
    if len(sys.argv) != 6:
        sys.exit(__doc__)
    try:
        count = combine(*sys.argv[1:])
    except (ValueError, OSError, zipfile.BadZipFile) as error:
        sys.exit(f"error: {error}")
    print(f"{sys.argv[5]}: {count} files")

"""Build the setup wizard from the zip that build.py makes. Needs Inno Setup 6.

Usage: build_installer.py MYSEQ_ZIP VERSION OUTPUT_FOLDER [--test]

--test builds a separate app, so a test does not touch a real installation.
"""
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ISCC = r"C:\Program Files (x86)\Inno Setup 6\ISCC.exe"


def linker_version(exe):
    """The Visual C++ version that built the exe. The runtime must be as new."""
    data = Path(exe).read_bytes()
    header = struct.unpack_from("<I", data, 0x3C)[0]
    if data[:2] != b"MZ" or data[header : header + 4] != b"PE\0\0":
        raise ValueError(f"{exe} is not a Windows program")
    return data[header + 26], data[header + 27]


def main(myseq_zip, version, output, *options):
    with tempfile.TemporaryDirectory() as folder:
        with zipfile.ZipFile(myseq_zip) as z:
            z.extractall(folder)
        source = Path(folder) / "MySEQ"
        server = source / "server.exe"
        if not server.exists():
            server = source / "MySEQ.server.exe"  # up to server 3.1.0
        major, minor = linker_version(server)
        if major != 14:
            raise ValueError(f"the server needs Visual C++ {major}, not 14")
        subprocess.run(
            [
                shutil.which("iscc") or ISCC,
                "/Qp",
                f"/DVersion={version}",
                f"/DSource={source}",
                f"/DVCMinor={minor}",
                f"/O{Path(output).resolve()}",
                *([f"/DFileVersion={version.replace('-', '.')}"] if re.fullmatch(r"\d+(-\d+){2,3}", version) else []),
                *(["/DTestBuild"] if "--test" in options else []),
                str(Path(__file__).with_name("installer.iss")),
            ],
            check=True,
        )


if __name__ == "__main__":
    if len(sys.argv) not in (4, 5) or sys.argv[4:] not in ([], ["--test"]):
        sys.exit(__doc__)
    try:
        main(*sys.argv[1:])
    except (ValueError, OSError, zipfile.BadZipFile, subprocess.CalledProcessError) as error:
        sys.exit(f"error: {error}")

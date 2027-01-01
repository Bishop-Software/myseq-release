import tempfile
import unittest
import zipfile
from pathlib import Path

import build

CLIENT = {"client.exe": b"client", "cfg/Zones.ini": b"zones"}
SERVER = {"server.exe": b"server", "patterns.ini": b"a"}


class CombineTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.dir = Path(folder.name)

    def combine(self, client=CLIENT, server=SERVER, server_tag="v2.0.0"):
        paths = []
        for name, files in (("client.1.0.0.zip", client), ("server.2.0.0.zip", server)):
            paths.append(self.dir / name)
            with zipfile.ZipFile(paths[-1], "w") as z:
                for file, data in files.items():
                    z.writestr(file, data)
        out = self.dir / "out" / "MySEQ.zip"
        build.combine(paths[0], "v1.0.0", paths[1], server_tag, out)
        with zipfile.ZipFile(out) as z:
            return {n: z.read(n) for n in z.namelist()}

    def test_everything_is_in_one_folder(self):
        result = self.combine()
        versions = result.pop("MySEQ/VERSIONS.txt").decode()
        self.assertEqual(result, {f"MySEQ/{n}": d for n, d in (CLIENT | SERVER).items()})
        self.assertIn("client v1.0.0", versions)
        self.assertIn("server v2.0.0", versions)

    def test_user_files_are_left_out(self):
        for name in ("config.ini", "myseqserver.ini"):
            self.assertNotIn(f"MySEQ/{name}", self.combine(server=SERVER | {name: b"x"}))

    def test_old_file_names(self):
        old = {"MySEQ.server.exe": b"server", "offsets.ini": b"a"}
        result = self.combine({"MySEQ.exe": b"client"}, old)
        self.assertLessEqual({"MySEQ/MySEQ.exe", "MySEQ/MySEQ.server.exe", "MySEQ/offsets.ini"}, result.keys())

    def test_missing_patterns_fail(self):
        with self.assertRaisesRegex(ValueError, "missing.*patterns.ini"):
            self.combine(server={"server.exe": b"server"})

    def test_same_license_is_included_once(self):
        client = CLIENT | {"LICENSE.txt": b"GPL\r\n<https://gnu.org/new>\r\n"}
        result = self.combine(client, SERVER | {"LICENSE": b"GPL <http://gnu.org/old>\n"})
        self.assertIn("MySEQ/LICENSE.txt", result)
        self.assertNotIn("MySEQ/LICENSE", result)

    def test_different_licenses_are_both_kept(self):
        result = self.combine(CLIENT | {"LICENSE.txt": b"GPL"}, SERVER | {"LICENSE": b"MIT"})
        self.assertLessEqual({"MySEQ/LICENSE.txt", "MySEQ/LICENSE"}, result.keys())

    def test_same_name_in_other_case_fails(self):
        with self.assertRaisesRegex(ValueError, "twice"):
            self.combine(server=SERVER | {"CFG/zones.ini": b"x"})

    def test_missing_program_fails(self):
        with self.assertRaisesRegex(ValueError, "missing.*client.exe"):
            self.combine(client={"cfg/Zones.ini": b"zones"})

    def test_wrong_version_fails(self):
        with self.assertRaisesRegex(ValueError, "not version"):
            self.combine(server_tag="v2.0.1")

    def test_unsafe_path_fails(self):
        with self.assertRaisesRegex(ValueError, "unsafe"):
            self.combine(server=SERVER | {"../evil.txt": b"x"})


if __name__ == "__main__":
    unittest.main()

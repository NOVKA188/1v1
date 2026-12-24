"""Lets release/Update.bat fetch a pretend game from a pretend GitHub.

    python tests/update_tests.py

Needs Windows and gcc. On Linux it uses mingw and Wine, which needs a curl.exe and
a tar.exe in its system32. Set CMD if Wine has to be started in some other way.
"""

import http.server
import io
import os
import pathlib
import shlex
import subprocess
import tempfile
import threading
import time
import unittest
import zipfile

ON_WINDOWS = os.name == "nt"
GCC = "gcc" if ON_WINDOWS else "x86_64-w64-mingw32-gcc"
CMD = shlex.split(os.environ.get("CMD", "wine cmd /c"))
UPDATE = (pathlib.Path(__file__).parent.parent / "release" / "Update.bat").read_bytes()
HOME = b"https://github.com/NOVKA188/1v1"
ZIP = "1v1-windows.zip"

# Writes down that it was started, and stays open for as long as it is told.
GAME = """
#include <stdio.h>
#include <stdlib.h>
#include <windows.h>
int main(int count, char **words) {
    FILE *file = fopen("started.txt", "a");
    fputs(VERSION " ", file);
    fclose(file);
    if (count > 1) Sleep(atoi(words[1]));
    return 0;
}
"""


class GitHub:
    """Answers like the pages behind the releases of a repository."""

    def __init__(self):
        self.newest = "0.5.1"
        self.file = b""
        self.cut_off = 0
        self.asked = []
        hub = self

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                hub.asked.append(self.path)
                if self.path == "/releases/latest":
                    self.lead_to(f"/releases/tag/v{hub.newest}" if hub.newest else "/releases")
                elif self.path == f"/releases/download/v{hub.newest}/{ZIP}" and hub.file:
                    self.lead_to("/elsewhere")
                elif self.path == "/elsewhere":
                    self.send_response(200)
                    self.send_header("Content-Length", str(len(hub.file)))
                    self.end_headers()
                    self.wfile.write(hub.file[:len(hub.file) - hub.cut_off])
                else:
                    self.send_error(404)

            def lead_to(self, path):
                self.send_response(302)
                self.send_header("Location", hub.address + path)
                self.send_header("Content-Length", "0")
                self.end_headers()

            def log_message(self, *_):
                pass

        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.address = f"http://127.0.0.1:{self.server.server_port}"
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def close(self):
        self.server.shutdown()
        self.server.server_close()


class UpdateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.games = {}
        with tempfile.TemporaryDirectory() as place:
            source = pathlib.Path(place, "game.c")
            source.write_text(GAME)
            for version in ["0.5.0", "0.5.1"]:
                exe = pathlib.Path(place, version + ".exe")
                subprocess.run([GCC, f'-DVERSION="{version}"', str(source), "-o", str(exe)], check=True)
                cls.games[version] = exe.read_bytes()

    def setUp(self):
        self.hub = GitHub()
        self.addCleanup(self.hub.close)
        self.update = UPDATE.replace(HOME, self.hub.address.encode())
        self.assertNotEqual(self.update, UPDATE)
        self.hub.file = self.packed()
        place = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.addCleanup(place.cleanup)
        self.place = pathlib.Path(place.name)
        self.folder = self.install("1v1")

    def packed(self, **changes):
        """The files of version 0.5.1 as a zip. None leaves one out."""
        files = {"1v1.exe": self.games["0.5.1"], "Version.txt": b"0.5.1\r\n",
                "Licenses.txt": b"new", "Update.bat": self.update}
        files.update({name.replace("_", "."): what for name, what in changes.items()})
        out = io.BytesIO()
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as pack:
            for name, what in files.items():
                if what is not None:
                    pack.writestr(name, what)
        return out.getvalue()

    def install(self, name):
        """A folder with version 0.5.0, and something that belongs to the player."""
        folder = self.place / name
        folder.mkdir()
        (folder / "1v1.exe").write_bytes(self.games["0.5.0"])
        (folder / "Version.txt").write_bytes(b"0.5.0\r\n")
        (folder / "Licenses.txt").write_bytes(b"old")
        (folder / "Update.bat").write_bytes(self.update)
        (folder / "mine.txt").write_bytes(b"mine")
        return folder

    def run_update(self, folder=None):
        """Starts it as a double click would, except that nobody presses keys."""
        folder = folder or self.folder
        command, where = [*CMD, "Update.bat"], folder
        if ON_WINDOWS:
            command, where = f'cmd /c ""{folder}\\Update.bat" "', self.place
        done = subprocess.run(command, cwd=where, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT, timeout=100)
        self.said = done.stdout.decode(errors="replace")
        return done.returncode

    def started(self, folder=None):
        """The versions that were started, in order. The game needs a moment for that."""
        file = (folder or self.folder) / "started.txt"
        for _ in range(100):
            if file.exists() and file.read_text():
                break
            time.sleep(0.1)
        return file.read_text().split() if file.exists() else []

    def check_new(self, folder=None):
        folder = folder or self.folder
        self.assertEqual(self.started(folder), ["0.5.1"], self.said)
        self.assertEqual((folder / "1v1.exe").read_bytes(), self.games["0.5.1"])
        self.assertEqual((folder / "Version.txt").read_bytes(), b"0.5.1\r\n")
        self.assertEqual((folder / "Licenses.txt").read_bytes(), b"new")
        self.assertFalse((folder / "1v1-update").exists(), "it cleans up")

    def check_old(self):
        self.assertEqual(self.started(), ["0.5.0"], self.said)
        self.assertEqual((self.folder / "1v1.exe").read_bytes(), self.games["0.5.0"])
        self.assertEqual((self.folder / "Version.txt").read_bytes(), b"0.5.0\r\n")
        self.assertEqual((self.folder / "Update.bat").read_bytes(), self.update)
        self.assertFalse((self.folder / "1v1-update").exists(), "it cleans up")

    def test_the_newest_version_takes_the_place_of_the_old_one(self):
        self.assertEqual(self.run_update(), 0, self.said)
        self.check_new()
        self.assertEqual((self.folder / "mine.txt").read_bytes(), b"mine")
        self.assertIn("0.5.1", self.said)

    def test_the_newest_version_is_not_fetched_again(self):
        self.hub.newest = "0.5.0"
        self.assertEqual(self.run_update(), 0, self.said)
        self.check_old()
        self.assertEqual(self.hub.asked, ["/releases/latest"])

    def test_it_can_replace_itself(self):
        # Whatever Windows still reads from the new file would leave a trace.
        for new in [b"echo trace>trace.txt\r\n" * 500, b"@echo off\r\n", b""]:
            folder = self.install(f"itself {len(new)}")
            self.hub.file = self.packed(Update_bat=new)
            self.assertEqual(self.run_update(folder), 0, self.said)
            self.check_new(folder)
            # Wine keeps a running batch file open, so nothing can replace it there.
            self.assertEqual((folder / "Update.bat").read_bytes(), new if ON_WINDOWS else self.update)
            self.assertFalse((folder / "trace.txt").exists(), "read on in the new file")

    def test_the_old_version_starts_without_internet(self):
        self.hub.close()
        self.run_update()
        self.check_old()
        self.assertIn("online", self.said)
        self.assertIn(self.hub.address + "/releases/latest", self.said, "the way to get it by hand")

    def test_the_old_version_starts_if_there_is_no_release(self):
        self.hub.newest = ""
        self.run_update()
        self.check_old()

    def test_a_broken_download_changes_nothing(self):
        whole = self.hub.file
        for what, file, cut_off in [("half of it", whole, len(whole) // 2), ("something else", b"sorry" * 5000, 0),
                ("nothing", b"", 0), ("no game in it", self.packed(**{"1v1_exe": None}), 0)]:
            with self.subTest(what):
                (self.folder / "started.txt").unlink(missing_ok=True)
                self.hub.file, self.hub.cut_off = file, cut_off
                self.run_update()
                self.check_old()
                self.assertIn("did not work", self.said)
                self.assertIn(self.hub.address + "/releases/latest", self.said, "the way to get it by hand")

    def test_it_waits_until_the_game_is_closed(self):
        run = [str(self.folder / "1v1.exe")] if ON_WINDOWS else [*CMD, "1v1.exe"]
        with subprocess.Popen([*run, "6000"], cwd=self.folder, stdin=subprocess.DEVNULL):
            self.assertEqual(self.started(), ["0.5.0"])
            (self.folder / "started.txt").unlink()
            self.assertEqual(self.run_update(), 0, self.said)
        self.assertIn("Close the game", self.said)
        self.check_new()

    def test_it_works_in_folders_with_odd_names(self):
        for name in ["My games (x86) & more!", "100% ^fun^ 'n; such, =", "Zoë's Spiele", "ゲーム"]:
            with self.subTest(name):
                folder = self.install(name)
                self.assertEqual(self.run_update(folder), 0, self.said)
                self.check_new(folder)

    def test_it_only_uses_the_programs_of_windows(self):
        # Whoever unpacks the game among their downloads may have anything lying there.
        for name in ["curl", "tar", "timeout"]:
            (self.folder / f"{name}.exe").write_bytes(self.games["0.5.0"])
        self.assertEqual(self.run_update(), 0, self.said)
        self.check_new()
        self.assertEqual(self.run_update(), 0, self.said)
        self.assertNotIn("0.5.0", self.started())

    def test_it_can_fetch_the_whole_game(self):
        for file in self.folder.iterdir():
            if file.name != "Update.bat":
                file.unlink()
        self.assertEqual(self.run_update(), 0, self.said)
        self.check_new()

    @unittest.skipUnless(ON_WINDOWS, "Wine cannot do this")
    def test_a_double_click_is_enough(self):
        os.startfile(self.folder / "Update.bat")
        self.said = ""
        self.check_new()


if __name__ == "__main__":
    unittest.main()

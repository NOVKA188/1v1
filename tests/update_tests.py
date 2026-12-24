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
WHOLE = "1v1-windows.zip"
SMALL = "1v1-update.zip"

# Writes down who it is and what its data says. Stays open for as long as it is told.
PROGRAM = """
#include <stdio.h>
#include <stdlib.h>
#include <windows.h>
char filling[EXTRA] = {1};
int main(int count, char **words) {
    char version[20] = "nothing";
    FILE *data = fopen("1v1.pck", "r");
    if (data) { fscanf(data, "%19s", version); fclose(data); }
    FILE *file = fopen("started.txt", "a");
    fprintf(file, "%s:%s ", NAME, version);
    fclose(file);
    if (count > 1) Sleep(atoi(words[1]));
    return 0;
}
"""


def zipped(files):
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as pack:
        for name, what in files.items():
            pack.writestr(name, what)
    return out.getvalue()


class GitHub:
    """Hands out the files in the release folder of a repository."""

    def __init__(self):
        self.files = {}
        self.cut_off = 0
        self.asked = []
        hub = self

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                place, name = self.path.rsplit("/", 1)
                if place == "/raw/HEAD/release":
                    hub.asked.append(name)
                    self.send_response(302)
                    self.send_header("Location", f"{hub.address}/elsewhere/{name}")
                    self.send_header("Content-Length", "0")
                    self.end_headers()
                elif place == "/elsewhere" and name in hub.files:
                    file = hub.files[name]
                    self.send_response(200)
                    self.send_header("Content-Length", str(len(file)))
                    self.end_headers()
                    self.wfile.write(file[:len(file) - hub.cut_off * (name != "Version.txt")])
                else:
                    self.send_error(404)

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
        cls.programs = {}
        with tempfile.TemporaryDirectory() as place:
            source = pathlib.Path(place, "program.c")
            source.write_text(PROGRAM)
            for name, extra in [("old", 1), ("new", 5000)]:
                exe = pathlib.Path(place, name + ".exe")
                subprocess.run([GCC, f'-DNAME="{name}"', f"-DEXTRA={extra}", str(source), "-o", str(exe)], check=True)
                cls.programs[name] = exe.read_bytes()

    def setUp(self):
        self.hub = GitHub()
        self.addCleanup(self.hub.close)
        self.update = UPDATE.replace(HOME, self.hub.address.encode())
        self.assertNotEqual(self.update, UPDATE)
        self.publish("0.5.1", "old")
        place = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.addCleanup(place.cleanup)
        self.place = pathlib.Path(place.name)
        self.folder = self.install("1v1")

    def version(self, version, program):
        """The files of a version, except for the program that it needs."""
        return {"1v1.pck": version.encode(), "Licenses.txt": b"licences of " + version.encode(),
                "Update.bat": self.update, "Version.txt": f"{version} {len(self.programs[program])}\n".encode()}

    def publish(self, version, program, **changes):
        files = self.version(version, program)
        files.update({name.replace("_", "."): what for name, what in changes.items()})
        self.hub.files = {"Version.txt": files["Version.txt"], SMALL: zipped(files),
                WHOLE: zipped({**files, "1v1.exe": self.programs[program]})}

    def install(self, name):
        """A folder with version 0.5.0, and something that belongs to the player."""
        folder = self.place / name
        folder.mkdir()
        for file, what in self.version("0.5.0", "old").items():
            (folder / file).write_bytes(what)
        (folder / "1v1.exe").write_bytes(self.programs["old"])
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
        """The games that were started, in order. They need a moment for that."""
        file = (folder or self.folder) / "started.txt"
        for _ in range(100):
            if file.exists() and file.read_text():
                break
            time.sleep(0.1)
        return file.read_text().split() if file.exists() else []

    def check(self, program, version, folder=None):
        """Whether this game was started, and all files in the folder belong to it."""
        folder = folder or self.folder
        self.assertEqual(self.started(folder), [f"{program}:{version}"], self.said)
        self.assertEqual((folder / "1v1.exe").read_bytes(), self.programs[program])
        for file, what in self.version(version, program).items():
            if file != "Update.bat":
                self.assertEqual((folder / file).read_bytes(), what)
        self.assertFalse((folder / "1v1-update").exists(), "it cleans up")

    def test_a_new_version_only_loads_what_changed(self):
        self.assertEqual(self.run_update(), 0, self.said)
        self.check("old", "0.5.1")
        self.assertEqual(self.hub.asked, ["Version.txt", SMALL])
        self.assertEqual((self.folder / "mine.txt").read_bytes(), b"mine")
        self.assertIn("0.5.1", self.said)

    def test_the_newest_version_is_not_loaded_again(self):
        self.publish("0.5.0", "old")
        self.assertEqual(self.run_update(), 0, self.said)
        self.check("old", "0.5.0")
        self.assertEqual(self.hub.asked, ["Version.txt"])

    def test_a_version_can_need_a_new_program(self):
        whole = zipped({**self.version("0.5.1", "new"), "1v1.exe": self.programs["new"]})
        self.publish("0.5.2", "new")
        self.hub.files[WHOLE] = whole  # The program was already new one version ago.
        self.assertEqual(self.run_update(), 0, self.said)
        self.check("new", "0.5.2")

    def test_it_brings_back_what_is_missing(self):
        for missing, files in [(["1v1.pck"], [SMALL]), (["1v1.exe"], [WHOLE, SMALL]), (["Version.txt"], [SMALL]),
                (["1v1.exe", "1v1.pck", "Version.txt", "Licenses.txt"], [WHOLE, SMALL])]:
            with self.subTest(missing):
                folder = self.install("without " + " ".join(missing))
                for name in missing:
                    (folder / name).unlink()
                self.hub.asked.clear()
                self.assertEqual(self.run_update(folder), 0, self.said)
                self.check("old", "0.5.1", folder)
                self.assertEqual(self.hub.asked, ["Version.txt", *files])

    def test_it_can_replace_itself(self):
        # Whatever Windows still reads from the new file would leave a trace.
        for new in [b"echo trace>trace.txt\r\n" * 500, b"@echo off\r\n", b""]:
            folder = self.install(f"itself {len(new)}")
            self.publish("0.5.1", "old", Update_bat=new)
            self.assertEqual(self.run_update(folder), 0, self.said)
            self.check("old", "0.5.1", folder)
            # Wine keeps a running batch file open, so nothing can replace it there.
            self.assertEqual((folder / "Update.bat").read_bytes(), new if ON_WINDOWS else self.update)
            self.assertFalse((folder / "trace.txt").exists(), "read on in the new file")

    def check_nothing_changed(self, said):
        self.check("old", "0.5.0")
        self.assertEqual((self.folder / "Update.bat").read_bytes(), self.update)
        self.assertIn(said, self.said)
        self.assertIn(f"{self.hub.address}/raw/HEAD/release/{WHOLE}", self.said, "the way to get it by hand")

    def test_the_old_version_starts_without_internet(self):
        self.hub.close()
        self.run_update()
        self.check_nothing_changed("Are you online?")

    def test_the_old_version_starts_if_nothing_is_there(self):
        self.hub.files.clear()
        self.run_update()
        self.check_nothing_changed("Are you online?")

    def test_a_broken_download_changes_nothing(self):
        def change(name, what):
            return lambda: self.hub.files.update({name: what})

        old = self.version("0.5.1", "old")
        for what, program, breaks in [
                ("half of it", "old", lambda: setattr(self.hub, "cut_off", 200)),
                ("nothing", "old", lambda: self.hub.files.pop(SMALL)),
                ("something else", "old", change(SMALL, b"sorry" * 5000)),
                ("no game in it", "old", change(SMALL, zipped({"Version.txt": old["Version.txt"]}))),
                ("no program", "new", lambda: self.hub.files.pop(WHOLE)),
                ("still the old program", "new", change(WHOLE, zipped({**old, "1v1.exe": self.programs["old"]}))),
                ("only the program", "new", lambda: self.hub.files.pop(SMALL))]:
            with self.subTest(what):
                (self.folder / "started.txt").unlink(missing_ok=True)
                self.publish("0.5.1", program)
                breaks()
                self.run_update()
                self.hub.cut_off = 0
                self.check_nothing_changed("did not work")

    def test_it_waits_until_the_game_is_closed(self):
        run = [str(self.folder / "1v1.exe")] if ON_WINDOWS else [*CMD, "1v1.exe"]
        with subprocess.Popen([*run, "6000"], cwd=self.folder, stdin=subprocess.DEVNULL):
            self.assertEqual(self.started(), ["old:0.5.0"])
            (self.folder / "started.txt").unlink()
            self.assertEqual(self.run_update(), 0, self.said)
        self.assertIn("Close the game", self.said)
        self.check("old", "0.5.1")

    def test_it_works_in_folders_with_odd_names(self):
        for name in ["My games (x86) & more!", "100% ^fun^ 'n; such, =", "Zoë's Spiele", "ゲーム"]:
            with self.subTest(name):
                folder = self.install(name)
                self.assertEqual(self.run_update(folder), 0, self.said)
                self.check("old", "0.5.1", folder)

    def test_it_only_uses_the_programs_of_windows(self):
        # Whoever unpacks the game among their downloads may have anything lying there.
        for name in ["curl", "tar", "tasklist", "find", "timeout"]:
            (self.folder / f"{name}.exe").write_bytes(self.programs["new"])
        self.assertEqual(self.run_update(), 0, self.said)
        self.check("old", "0.5.1")
        self.assertEqual(self.run_update(), 0, self.said)
        self.assertNotIn("new:0.5.1", self.started())

    def test_it_has_the_line_ends_of_windows(self):
        self.assertEqual(UPDATE.count(b"\n"), UPDATE.count(b"\r\n"), "Windows misses labels otherwise")

    @unittest.skipUnless(ON_WINDOWS, "Wine cannot do this")
    def test_a_double_click_is_enough(self):
        os.startfile(self.folder / "Update.bat")
        self.said = ""
        self.check("old", "0.5.1")


if __name__ == "__main__":
    unittest.main()

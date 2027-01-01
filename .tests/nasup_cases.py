"""Test nasup: a class that keeps the files in a dict replaces the server."""
import contextlib, io, os, sys, tempfile, time
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path

sys.dont_write_bytecode = True
script = Path(__file__).resolve().parent.parent / "scripts/.local/bin/nasup"
loader = SourceFileLoader("nasup", str(script))
nasup = module_from_spec(spec_from_loader("nasup", loader))
loader.exec_module(nasup)

work = Path(tempfile.mkdtemp())     # small, stays in /tmp until the next boot
music = work / "music"
remote = {"Music": None}            # path: content, None for folders
requests, failed, offline, refuse = [], False, False, False


class Server:
    def __init__(self, url, login):
        pass

    def ask(self, method, path, body=None, headers=None, size=None):
        requests.append((method, path))
        if offline:
            raise nasup.Offline("server not reachable")
        if method == "MKCOL":
            remote[path] = None
        elif method == "PUT":
            if refuse:
                return 507, b""
            assert headers["If-None-Match"] == "*" and path not in remote
            remote[path] = body if isinstance(body, bytes) else body.read()
        return 201, b""

    def listing(self, folder):
        requests.append(("PROPFIND", folder))
        if offline:
            raise nasup.Offline("server not reachable")
        if folder not in remote:
            return None
        return {p.rsplit("/", 1)[1]: None if c is None else len(c)
                for p, c in remote.items() if p.rpartition("/")[0] == folder}


nasup.Server, nasup.STATE = Server, work / "state"
nasup.read_conf = lambda: ("https://server.example", "me", [("Music", music)])
nasup.metered = lambda: False
nasup.popup = lambda *a, **k: None
nasup.subprocess = type("NoPrograms", (), {"run": staticmethod(lambda *a, **k: None)})


def song(name, text=b"song", age=60):
    path = music / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(text)
    os.utime(path, (time.time() - age,) * 2)


def start(*args):
    """Run nasup, returns its exit code"""
    requests.clear()
    sys.argv = ["nasup", *args]
    with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
        try:
            nasup.main()
        except SystemExit as e:
            return e.code
    return 0


def check(text, good):
    global failed
    print(f"{'ok     ' if good else 'FAILED '} {text}")
    failed = failed or not good


song("album/01_a.opus")
start("--quiet")
check("a new song is uploaded", remote.get("Music/album/01_a.opus") == b"song")
start("--quiet")
check("nothing new: the server is not asked", not requests)
start()
check("by hand the server is always asked", bool(requests))

song("album/02_b.opus")
start("--quiet")
check("a second song is uploaded", "Music/album/02_b.opus" in remote)

song("album/01_a.opus", b"changed here")
start("--quiet")
check("a changed file is compared", bool(requests))
check("but never overwritten", remote["Music/album/01_a.opus"] == b"song")

del remote["Music/album/02_b.opus"]
start()
check("a song deleted on the server is not uploaded again", "Music/album/02_b.opus" not in remote)
start("--quiet", "--again")
check("--again uploads it", "Music/album/02_b.opus" in remote)

song("album/03_c.opus")
offline = True
start("--quiet")
offline = False
start("--quiet")
check("after the server was away the song follows", "Music/album/03_c.opus" in remote)

song("album/04_d.opus")
refuse = True
check("an error of the server is reported", start("--quiet") == 1)
refuse = False
start("--quiet")
check("and the song is tried again", "Music/album/04_d.opus" in remote)

song("album/05_e.opus")
start("--dry")
check("--dry uploads nothing", "Music/album/05_e.opus" not in remote)
start("--quiet")
check("and does not hide the song from the next run", "Music/album/05_e.opus" in remote)

real, nasup.upload = nasup.upload, lambda *a: False
song("album/06_f.opus")
start("--quiet")
nasup.upload = real
start("--quiet")
check("a file that was still being written follows", "Music/album/06_f.opus" in remote)

sys.exit(failed)

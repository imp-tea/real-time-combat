"""Run the local data builder with its own copy of Pillow."""
from pathlib import Path
import os
import subprocess
import sys
import venv


def main():
    if sys.version_info < (3, 11):
        raise SystemExit("Install Python 3.11 or newer from https://www.python.org/downloads/ first.")
    here = Path(__file__).resolve().parent
    env = here / ".venv"
    python = env / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
    if not python.exists():
        print("Preparing an isolated Python environment…", flush=True)
        venv.create(env, with_pip=True)
    subprocess.run([python, "-m", "pip", "install", "--disable-pip-version-check",
                    "--only-binary=:all:", "-r", here / "requirements.txt"], check=True)
    return subprocess.call([python, here / "build.py", *sys.argv[1:]])


if __name__ == "__main__":
    sys.exit(main())

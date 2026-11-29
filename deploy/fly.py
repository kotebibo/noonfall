"""Deploy the checked-in revision. Usage: python deploy/fly.py FLY_APP_NAME"""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile
from zipfile import ZipFile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", help="the team's Fly app with its deployment secrets configured")
    args = parser.parse_args()
    fly = shutil.which("flyctl") or shutil.which("fly")
    if not fly:
        parser.exit(1, "Install flyctl and sign in to the team's Fly organisation.\n")
    root = Path(__file__).resolve().parents[1]
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip()
    with tempfile.TemporaryDirectory() as directory:
        archive = Path(directory) / "source.zip"
        context = Path(directory) / "source"
        subprocess.run(["git", "archive", "--format=zip", "-o", archive, revision,
                        "Dockerfile", "fly.toml", "deploy", "game", "server/src",
                        "server/package.json", "package.json", "pnpm-lock.yaml",
                        "pnpm-workspace.yaml", "tools/build-web.sh", "tools/gzip_web.py", "tools/art/web_packs.py", "tools/art/manifests",
                        "target/idl"],
                       cwd=root, check=True)
        with ZipFile(archive) as source:
            source.extractall(context)
        subprocess.run([fly, "deploy", "--app", args.app, "--ha=false", "--remote-only",
                        "--build-arg", f"REVISION={revision}"], cwd=context, check=True)


if __name__ == "__main__":
    main()

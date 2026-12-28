"""Takes the public files of a release, checks their checksums and exports the test game: python prepare.py TAG OUT"""
import os, pathlib, shutil, subprocess, sys
import release_files

here, out = pathlib.Path(__file__).resolve().parent, pathlib.Path(sys.argv[2]).resolve()
work = pathlib.Path("work").resolve(); work.mkdir(); out.mkdir()
info = release_files.release(sys.argv[1]); print("Release", info["tag_name"], info["published_at"])
with release_files.open_zip(release_files.asset(info, "_linux.x86_64.zip"), work, True) as z:
    editor = pathlib.Path(z.extract(max(z.infolist(), key=lambda f: f.file_size), work))
editor.chmod(0o755)
(editor.parent / "._sc_").touch(); (editor.parent / "_sc_").touch()  # Keeps its settings beside itself.
with release_files.open_zip(release_files.asset(info, "_export_templates.tpz"), work, True) as z:
    files = {f.filename.split("/")[-1]: f for f in z.infolist()}
    version = z.read(files["version.txt"]).decode().strip()
    templates = editor.parent / "editor_data" / "export_templates" / version; templates.mkdir(parents=True)
    for name in ("version.txt", "linux_release.x86_64", "windows_release_x86_64.exe", "android_release.apk", "android_debug.apk"):
        (templates / name).write_bytes(z.read(files[name])); (templates / name).chmod(0o755)
for old in work.glob("*.tpz"): old.unlink()
def run(*a, t=600):
    done = subprocess.run([str(editor), "--headless", *a], capture_output=True, text=True, errors="replace", timeout=t)
    return done.stdout + done.stderr
print("Editor", run("--version").strip().splitlines()[-1], "| templates", version)

# The class and its description are in the public editor.
docs = work / "docs"; docs.mkdir(); text = run("--doctool", str(docs))
page = next(iter(docs.rglob("BlaziumBugReportForm.xml")), None)
print("PASS" if page else "FAIL", "editor: BlaziumBugReportForm is in the class reference of the public editor", "" if page else text[-600:])
if page:
    body = page.read_text(encoding="utf-8")
    print("PASS" if all(w in body for w in ('name="open"', 'name="close"', 'name="finished"', 'name="form_theme"')) else "FAIL", "editor: it has open, close, finished and form_theme")

game = here / "game"
subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", str(out / "k.pem"), "-out", str(out / "c.pem"), "-days", "2",
                "-subj", "/CN=api.blazium.online", "-addext", "subjectAltName=DNS:api.blazium.online"], check=True, capture_output=True)
shutil.copy(out / "c.pem", game / "stand_in.crt")
run("--editor", "--path", str(game), "--quit", t=300)
data = editor.parent / "editor_data"
settings = next(iter(data.glob("editor_settings*.tres")), None)
if settings is None:
    settings = data / "editor_settings-4.8.tres"; settings.write_text('[gd_resource type="EditorSettings" format=3]\n\n[resource]\n')
with open(settings, "a") as f:
    f.write('export/android/java_sdk_path = "%s"\nexport/android/android_sdk_path = "%s"\n' % (os.environ["JAVA_HOME_17_X64"], os.environ["ANDROID_HOME"]))
subprocess.run(["keytool", "-genkeypair", "-keystore", str(work / "k.jks"), "-alias", "test", "-storepass", "testtest", "-keypass", "testtest", "-keyalg", "RSA",
                "-keysize", "2048", "-validity", "9000", "-dname", "CN=Test"], check=True, capture_output=True)
os.environ.update(GODOT_ANDROID_KEYSTORE_RELEASE_PATH=str(work / "k.jks"), GODOT_ANDROID_KEYSTORE_RELEASE_USER="test", GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="testtest")
run("--path", str(game), "--import")
for name, path in (("Linux", "game.x86_64"), ("Windows", "game.exe"), ("Android", "game.apk")):
    text = run("--path", str(game), "--export-release", name, str(out / path))
    if not (out / path).exists(): print(text[-3000:]); sys.exit(f"no game for {name}")
    print("Exported", path, (out / path).stat().st_size)

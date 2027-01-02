"""Shared HTTP helpers for the isolated development app tests."""
import re
import http.cookiejar
import os
from pathlib import Path
import subprocess
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from contextlib import contextmanager

dll = Path("src/GuruvayurEvents.Web/bin/Release/net10.0/GuruvayurEvents.Web.dll").resolve()
base = "http://127.0.0.1:5100"
client = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))

def request(path, status=200, fields=None, headers=None, browser=client):
    data = fields if isinstance(fields, bytes) else urllib.parse.urlencode(fields, doseq=True).encode() if fields is not None else None
    try:
        response = browser.open(urllib.request.Request(base + path, data, headers or {}), timeout=4)
    except urllib.error.HTTPError as error:
        response = error
    with response:
        body = response.read().decode()
        assert response.status == status, (path, response.status, body[:600])
        return body

@contextmanager
def server(root, environment, enabled, passfile=None):
    env = dict(os.environ, DOTNET_ENVIRONMENT=environment, ASPNETCORE_ENVIRONMENT=environment,
               LocalDemo__Enabled=enabled, LocalDemo__Postgres="false", ASPNETCORE_URLS=base, DOTNET_ROLL_FORWARD="Major")
    if passfile:
        env.update(LocalDemo__Postgres="true", LocalDemo__Passfile=str(passfile))
    with tempfile.TemporaryFile() as log:
        process = subprocess.Popen(["dotnet", str(dll)], env=env, cwd=root, stdout=log, stderr=log)
        try:
            for _ in range(100):
                time.sleep(.1)
                assert process.poll() is None
                log.seek(0)
                if b"Now listening on:" in log.read():
                    break
            else:
                raise RuntimeError("Demo failed to start")
            yield
        except Exception:
            log.seek(0)
            print(log.read().decode()[-1500:])
            raise
        finally:
            process.terminate()
            process.wait(timeout=10)

def sign_in(root):
    shortcut = (Path(root) / "artifacts/staff.html").read_text()
    key = re.search('name="key" value="([^"]+)"', shortcut)[1]
    assert "Demo Admin" in request("/demo-staff", fields={"key": key})

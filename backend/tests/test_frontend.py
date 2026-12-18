from pathlib import Path
import os
import subprocess
import threading
import time as clock
import uvicorn
import psycopg
from conftest import app, sign_token
from test_role_requests import request_case
import pytest

@pytest.mark.skipif(os.getenv('RUN_BROWSER') != '1', reason='optional Edge integration')
def test_browser(role_catalog, request_case, jwt_key):
    with psycopg.connect(role_catalog[1]) as c:
        c.execute("INSERT INTO employees(full_name) SELECT 'Тест '||n FROM generate_series(1,30) n")
    server = uvicorn.Server(uvicorn.Config(app, host='127.0.0.1', port=8108, log_level='warning'))
    t = threading.Thread(target=server.run, daemon=True)
    t.start()
    try:
        for i in range(50):
            if server.started:
                break
            clock.sleep(0.1)
        assert server.started
        subprocess.run(['node', 'tests/browser.mjs'], cwd=Path(__file__).resolve().parents[2] / 'frontend', env={**os.environ, 'TOKEN': sign_token(1, jwt_key), 'PLAIN': sign_token(4, jwt_key)}, check=True)
    finally:
        server.should_exit = True
        t.join(5)

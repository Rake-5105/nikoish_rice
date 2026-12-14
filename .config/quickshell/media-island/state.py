#!/usr/bin/env python3
"""Local-only SQLite preferences, track offsets and lyric cache."""
import json, os, sqlite3, sys, hashlib, time
from pathlib import Path
from contextlib import contextmanager
ROOT = Path(os.environ.get('XDG_STATE_HOME') or Path.home()/'.local/state')/'media-island'
DEFAULT = dict(accent=True, reactive=True, karaoke=True, crossfade=True, marquee=True, fullscreen=True, fallback=True, cache=True, font='JetBrainsMono Nerd Font Mono', fontDelta=0, width=460, height=158, animation=520, color='#d6d6d6', language='auto')
@contextmanager
def connection():
    ROOT.mkdir(mode=0o700, parents=True, exist_ok=True)
    db=sqlite3.connect(ROOT/'state.sqlite3', timeout=5)
    try:
        with db:
            db.execute('CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT NOT NULL, updated REAL NOT NULL)')
            yield db
    finally:
        db.close()

def get(k, default=None):
    with connection() as db:
        row=db.execute('SELECT v FROM kv WHERE k=?',(k,)).fetchone()
    return json.loads(row[0]) if row else default

def put(k,v):
    with connection() as db:
        db.execute('INSERT OR REPLACE INTO kv VALUES (?,?,?)',(k,json.dumps(v,ensure_ascii=False),time.time()))
        if k.startswith('cache:'):
            db.execute("DELETE FROM kv WHERE k IN (SELECT k FROM kv WHERE k LIKE 'cache:%' ORDER BY updated DESC LIMIT -1 OFFSET 300)")

def key(title,artist,duration):
    return hashlib.sha256(json.dumps([title.casefold().strip(),artist.casefold().strip(),round(float(duration))],ensure_ascii=False).encode()).hexdigest()

def settings():
    with connection() as db:
        rows = dict(db.execute("SELECT substr(k,9), v FROM kv WHERE k LIKE 'setting:%'"))
    return {k:json.loads(rows[k]) if k in rows else v for k,v in DEFAULT.items()}

if __name__=='__main__':
    try:
        cmd=sys.argv[1]
        if cmd=='settings': print(json.dumps(settings()))
        elif cmd=='set' and sys.argv[2] in DEFAULT: put('setting:'+sys.argv[2],json.loads(sys.argv[3]))
        elif cmd=='offset': put('offset:'+key(*sys.argv[2:5]),max(-30,min(30,float(sys.argv[5]))))
        elif cmd=='get-offset': print(json.dumps(get('offset:'+key(*sys.argv[2:5]),0)))
        elif cmd=='clear-cache':
            with connection() as db: db.execute("DELETE FROM kv WHERE k LIKE 'cache:%'")
    except Exception as e:
        print(str(e),file=sys.stderr); sys.exit(1)

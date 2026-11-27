import csv
import re
import sqlite3
from pathlib import Path
from .generate import ROOT, TABLES


def connect(url=None):
    if url:
        import psycopg
        return psycopg.connect(url)
    path=ROOT/'data/mealmetrics.sqlite'
    conn=sqlite3.connect(path)
    conn.execute('PRAGMA foreign_keys=ON')
    return conn


def load(conn, raw=ROOT/'data/raw', postgres=False):
    """Rebuild ONLY the MealMetrics tables. Use a dedicated database."""
    cur=conn.cursor()
    for t in reversed(TABLES): cur.execute(f'DROP TABLE IF EXISTS {t}')
    for statement in (ROOT/'sql/schema.sql').read_text().split(';'):
        if statement.strip() and not all(l.strip().startswith('--') for l in statement.strip().splitlines()): cur.execute(statement)
    for t in TABLES:
        with (Path(raw)/f'{t}.csv').open(encoding='utf-8',newline='') as f:
            reader=csv.reader(f); cols=next(reader)
            if postgres:
                with cur.copy(f'COPY {t} ({",".join(cols)}) FROM STDIN WITH (FORMAT CSV, NULL \'\')') as copy:
                    # CSV header has already been consumed; stream raw rows through COPY.
                    while chunk:=f.read(1024*1024): copy.write(chunk)
            else:
                placeholders=','.join('?' for _ in cols)
                cur.executemany(f'INSERT INTO {t} ({",".join(cols)}) VALUES ({placeholders})', (tuple(None if x=='' else x for x in r) for r in reader))
    conn.commit()


def queries(path=ROOT/'sql/analysis.sql'):
    parts=re.split(r'^-- name: ([a-z0-9_]+)\s*$',Path(path).read_text(),flags=re.M)
    return {parts[i]:parts[i+1].strip() for i in range(1,len(parts),2)}


def export(conn,out=ROOT/'data/processed'):
    out=Path(out); out.mkdir(parents=True,exist_ok=True)
    counts={}
    for name,query in queries().items():
        cur=conn.cursor(); cur.execute(query); cols=[c[0] for c in cur.description]; rows=cur.fetchall()
        with (out/f'{name}.csv').open('w',newline='',encoding='utf-8') as f:
            w=csv.writer(f); w.writerow(cols); w.writerows(rows)
        counts[name]=len(rows)
    return counts

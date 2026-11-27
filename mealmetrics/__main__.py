import argparse
import os
from .generate import generate
from .db import connect,load,export
from .dashboard import build as dashboard
from .report import build as report


def main():
    p=argparse.ArgumentParser(description='Rebuild MealMetrics from deterministic synthetic data.')
    p.add_argument('--database-url',default=os.environ.get('DATABASE_URL'),help='Optional dedicated PostgreSQL connection string; default SQLite.')
    p.add_argument('--reuse-data',action='store_true',help='Load the supplied raw CSVs without regenerating them.')
    a=p.parse_args()
    if not a.reuse_data: print('Generated:',generate())
    conn=connect(a.database_url)
    try:
        load(conn,postgres=bool(a.database_url)); print('Exported:',export(conn))
    finally: conn.close()
    print('Dashboard:',dashboard()); print('Report:',report())

if __name__=='__main__': main()

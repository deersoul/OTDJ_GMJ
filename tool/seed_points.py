"""Export only the public building and neighborhood coordinates to SQL batches."""
import json
import sqlite3
import sys
from pathlib import Path

def export(db, folder):
    folder.mkdir(exist_ok=True, parents=True)
    for table in ('place', 'building'):
        rows = db.execute('select * from ' + table).fetchall()
        for n in range(0,len(rows),6000):
            batch = json.dumps(rows[n:n+6000], ensure_ascii=False, separators=(',',':'))
            data = batch.replace("'", "''")
            sql = f"""insert into ontong.{table}
            select r->>0,{'' if table=='building' else 'r->>1,'}(r->>-2)::float8,(r->>-1)::float8
            from jsonb_array_elements('{data}'::jsonb) r
            on conflict ({'key' if table=='building' else 'name,address'})
            do update set lat=excluded.lat,lon=excluded.lon;"""
            (folder / f'{table}_{n:05d}.sql').write_text(sql,encoding='utf-8')

if __name__ == '__main__':
    export(sqlite3.connect(sys.argv[1]),Path(sys.argv[2]))

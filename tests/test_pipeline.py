import csv
import sqlite3
from pathlib import Path
import pytest
from mealmetrics.db import load, queries
from mealmetrics.generate import ROOT, generate

@pytest.fixture(scope='module')
def db():
    conn=sqlite3.connect(':memory:'); conn.execute('PRAGMA foreign_keys=ON'); load(conn)
    yield conn
    conn.close()

def rows(db,name):
    c=db.execute(queries()[name]); cols=[x[0] for x in c.description]
    return [dict(zip(cols,r)) for r in c.fetchall()]

def test_all_queries_execute(db):
    assert len(queries())==29
    for name in queries(): assert rows(db,name), name

def test_integrity(db):
    assert db.execute('PRAGMA foreign_key_check').fetchall()==[]
    assert all(r['violations']==0 for r in rows(db,'data_quality'))

def test_counts_and_gmv(db):
    k=rows(db,'overview')[0]
    assert k['sessions']==100000 and k['active_users']==5000
    assert k['submitted_orders']==db.execute('SELECT COUNT(*) FROM orders').fetchone()[0]
    assert k['completed_orders']==db.execute("SELECT COUNT(*) FROM orders WHERE status='completed'").fetchone()[0]
    assert k['gmv_inr']==pytest.approx(db.execute("SELECT SUM(amount_paise)/100.0 FROM orders WHERE status='completed'").fetchone()[0])
    assert k['aov_inr']==pytest.approx(k['gmv_inr']/k['completed_orders'],abs=.01)

def test_funnel(db):
    f=rows(db,'funnel'); k=rows(db,'overview')[0]
    assert f[0]['sessions']==k['sessions'] and f[-1]['sessions']==k['completed_orders']
    assert all(a['sessions']>=b['sessions'] for a,b in zip(f,f[1:]))
    assert sum(r['dropoff_sessions'] for r in f[1:])==k['sessions']-k['completed_orders']

def test_cohort(db):
    c=rows(db,'cohort_retention'); assert len(c)==21
    assert all(0<=r['retention_pct']<=100 and r['retained_users']<=r['cohort_size'] for r in c)
    assert all(r['retention_pct']==100 for r in c if r['month_number']==0)
    assert sum(r['cohort_size'] for r in c if r['month_number']==0)==rows(db,'repeat_purchase')[0]['ordering_users']

def test_rfm(db):
    r=rows(db,'rfm_scores'); assert len(r)==rows(db,'repeat_purchase')[0]['ordering_users']
    assert len({x['user_id'] for x in r})==len(r)
    assert all(1<=x[k]<=5 for x in r for k in ('r_score','f_score','m_score'))

def test_root_cause(db):
    a=rows(db,'weekly_payment_anomaly')[0]
    assert (a['week_start'],a['site_name'],a['device'])==('2026-05-11','Maple Business Centre','Android')
    assert a['change_pp']>15

def test_aggregate_reconciliation(db):
    k=rows(db,'overview')[0]
    for name in ('daily_kpis','monthly_kpis','site_performance','device_performance'):
        r=rows(db,name); assert sum(x['completed_orders'] for x in r)==k['completed_orders']; assert sum(x['gmv_inr'] for x in r)==pytest.approx(k['gmv_inr'])
    assert sum(x['gmv_inr'] for x in rows(db,'menu_performance'))==pytest.approx(k['gmv_inr'])

def test_deterministic_generation(tmp_path):
    a=tmp_path/'a'; b=tmp_path/'b'; generate(a,seed=9,n_users=30,n_sessions=200); generate(b,seed=9,n_users=30,n_sessions=200)
    for f in a.glob('*.csv'): assert f.read_bytes()==(b/f.name).read_bytes()

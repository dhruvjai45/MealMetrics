"""Generate fictional cafeteria records; no real people or HungerBox data."""
import csv
import random
from collections import defaultdict, Counter
from datetime import date, datetime, time, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
START = date(2026, 1, 1)
END = date(2026, 6, 30)
TABLES = ('sites','users','vendors','menu_items','sessions','app_events','orders','order_items')
FIELDS = {
 'sites':'site_id site_name site_type', 'users':'user_id site_id signup_date user_type',
 'vendors':'vendor_id site_id vendor_name cuisine', 'menu_items':'item_id vendor_id item_name category price_paise',
 'sessions':'session_id user_id site_id session_ts session_date week_start month_start month_index day_index hour device checkout_variant',
 'app_events':'event_id session_id event_name event_ts step',
 'orders':'order_id session_id vendor_id status payment_method failure_reason is_preorder amount_paise prep_minutes rating',
 'order_items':'order_id item_id quantity unit_price_paise'}


def generate(out=ROOT/'data/raw', seed=42, n_users=5000, n_sessions=100000):
    rng = random.Random(seed)
    out = Path(out); out.mkdir(parents=True, exist_ok=True)
    files = {t: (out/f'{t}.csv').open('w',newline='',encoding='utf-8') for t in TABLES}
    writers = {t: csv.writer(f) for t,f in files.items()}
    counts = Counter()
    def write(t,*row):
        writers[t].writerow(row); counts[t]+=1
    try:
        for t in TABLES: writers[t].writerow(FIELDS[t].split())
        sites = [(1,'Orchid Tech Park','Corporate'),(2,'Maple Business Centre','Corporate'),(3,'Cedar University','Campus'),(4,'Lotus Research Park','Corporate'),(5,'Pine Institute','Campus')]
        vendor_map=defaultdict(list); items=defaultdict(list)
        cuisines = [('North Indian',[('Rajma Rice','Main',105),('Thali','Main',155),('Chole Kulche','Main',90),('Lassi','Beverage',45)]),('South Indian',[('Masala Dosa','Main',110),('Idli','Breakfast',65),('Uttapam','Main',100),('Filter Coffee','Beverage',40)]),('Cafe',[('Sandwich','Snack',100),('Poha','Breakfast',55),('Cold Coffee','Beverage',85),('Brownie','Dessert',70)]),('Quick Bites',[('Veg Roll','Snack',95),('Pasta','Main',135),('Fruit Bowl','Snack',75),('Lemonade','Beverage',40)])]
        for sid,name,kind in sites:
            write('sites',sid,name,kind)
            for j,(cuisine,menu) in enumerate(cuisines):
                vid=(sid-1)*4+j+1; vendor_map[sid].append(vid)
                write('vendors',vid,sid,f'{name.split()[0]} {cuisine}',cuisine)
                for k,(item,category,price) in enumerate(menu):
                    iid=(vid-1)*4+k+1; cost=(price+rng.choice([0,5,10]))*100
                    write('menu_items',iid,vid,item,category,cost); items[vid].append((iid,cost))
        users={}; weights=[]; user_ids=list(range(1,n_users+1))
        for uid in user_ids:
            sid=rng.choices([1,2,3,4,5],[25,25,20,17,13])[0]
            signup=START+timedelta(days=rng.choices(range(151),weights=[3 if i<30 else 1 for i in range(151)])[0])
            affinity=rng.choices(['casual','regular','enthusiast'],[42,43,15])[0]
            users[uid]=(sid,signup,affinity); weights.append({'casual':1,'regular':3,'enthusiast':7}[affinity])
            write('users',uid,sid,signup,'student' if sid in (3,5) else 'employee')
        # Each user gets at least one session; subsequent activity is weighted by affinity.
        chosen=user_ids+rng.choices(user_ids,weights,k=max(0,n_sessions-n_users))
        rng.shuffle(chosen); event_id=0; order_id=0
        for sess,uid in enumerate(chosen,1):
            sid,signup,affinity=users[uid]
            d=signup+timedelta(days=rng.randrange((END-signup).days+1))
            if d.weekday()>=5 and sid not in (3,5) and rng.random()<.8:
                candidate=d-timedelta(days=d.weekday()-4)
                if candidate>=signup: d=candidate
            # Leave enough room for every event to remain on the session date.
            hour=rng.choices([8,9,10,11,12,13,14,15,16,17,18,19],[4,7,4,6,19,24,13,5,4,6,5,3])[0]
            ts=datetime.combine(d,time(hour,rng.randrange(60),rng.randrange(60)))
            device=rng.choices(['Android','iOS','Web','Kiosk'],[48,25,17,10])[0]
            variant='express' if d>=date(2026,3,1) and rng.random()<.40 else 'standard'
            write('sessions',sess,uid,sid,ts.isoformat(sep=' '),d,d-timedelta(days=d.weekday()),d.replace(day=1),d.year*12+d.month,(d-START).days,hour,device,variant)
            step=0
            def event(name, extra_seconds=0):
                nonlocal event_id,step
                event_id+=1; step+=1
                write('app_events',event_id,sess,name,(ts+timedelta(seconds=step*19+extra_seconds)).isoformat(sep=' '),step)
            event('app_open')
            if rng.random()>=.94: continue
            event('menu_view')
            if rng.random()>={'casual':.78,'regular':.86,'enthusiast':.90}[affinity]: continue
            event('add_to_cart')
            if rng.random()>=.91: continue
            event('checkout_started')
            if rng.random()>=(.91 if variant=='express' else .87): continue
            event('order_submitted'); order_id+=1
            vid=rng.choices(vendor_map[sid],[35,29,22,14])[0]
            payment=rng.choices(['UPI','Meal Card','Card','Cash'],[52,27,15,6])[0]
            preorder=int(rng.random()<(.27 if d>=date(2026,3,1) else .15))
            # Known synthetic incident: Android payment failures at site 2 during May 11–17.
            incident=(sid==2 and device=='Android' and date(2026,5,11)<=d<=date(2026,5,17) and payment!='Cash')
            fail_p=.29 if incident else (.005 if payment=='Cash' else .035)
            prep=None; rating=None; reason=None
            if rng.random()<fail_p:
                status='payment_failed'; reason='gateway_timeout' if incident else rng.choice(['payment_declined','gateway_timeout']); event('payment_failed')
            else:
                event('payment_success')  # Payment or cash-order acceptance.
                slow=vid in (8,16)
                cancel_p=.09 if slow else .025
                if rng.random()<cancel_p:
                    status='cancelled'; reason=rng.choice(['long_wait','user_cancelled','item_unavailable']); event('order_cancelled')
                else:
                    status='completed'
                    prep=max(2,round(rng.gauss(16 if slow else 8,3) + (2 if hour in (12,13) else 0) - (2 if preorder else 0)))
                    event('order_completed', prep*60)
                    if rng.random()<.33: rating=min(5,max(1,round(rng.gauss(4.5-(prep-8)*.09,.65))))
            basket=rng.sample(items[vid],rng.choices([1,2,3],[65,30,5])[0]); lines=[]
            for iid,price in basket:
                qty=1 if rng.random()<.91 else 2; lines.append((iid,qty,price))
            total=sum(q*p for _,q,p in lines)
            write('orders',order_id,sess,vid,status,payment,reason,preorder,total,prep,rating)
            for iid,qty,price in lines: write('order_items',order_id,iid,qty,price)
    finally:
        for f in files.values(): f.close()
    return dict(counts)

"""Build a standalone, offline Plotly dashboard from SQL exports."""
from pathlib import Path
import html
import pandas as pd
import plotly.express as px
import plotly.graph_objects as go
from plotly.offline import get_plotlyjs
from .generate import ROOT


def build(out=ROOT/'dashboard/index.html', source=ROOT/'data/processed'):
    source=Path(source); out=Path(out); out.parent.mkdir(parents=True,exist_ok=True)
    def read(name): return pd.read_csv(source/f'{name}.csv')
    k=read('overview').iloc[0]; rep=read('repeat_purchase').iloc[0]
    color='#147d73'; palette=['#147d73','#4069a0','#e3984d','#8265a9','#5d9ec2']
    charts=[]
    def add(fig,title,desc,wide=False):
        fig.update_layout(template='plotly_white',font=dict(family='Arial',color='#233b48',size=12),margin=dict(l=45,r=20,t=25,b=40),height=340,colorway=palette,legend=dict(orientation='h',y=-.23),paper_bgcolor='white',plot_bgcolor='white')
        charts.append(f'<article class="panel {"wide" if wide else ""}"><h3>{html.escape(title)}</h3><p>{html.escape(desc)}</p>'+fig.to_html(full_html=False,include_plotlyjs=False,config={'responsive':True,'displaylogo':False})+'</article>')
    f=read('funnel'); labels=f.event_name.str.replace('_',' ').str.title().tolist(); site=read('funnel_by_site')
    fig=go.Figure(go.Funnel(y=labels,x=f.sessions.tolist(),textinfo='value+percent initial',marker=dict(color=color)))
    names=['All sites']+sorted(site.site_name.unique())
    for name in names[1:]:
        vals=site[site.site_name==name].set_index('event_name').reindex(f.event_name).sessions.fillna(0)
        fig.add_trace(go.Funnel(y=labels,x=vals.tolist(),visible=False,textinfo='value+percent initial',marker=dict(color=color)))
    fig.update_layout(updatemenus=[dict(buttons=[dict(label=n,method='update',args=[{'visible':[j==i for j in range(len(names))]}]) for i,n in enumerate(names)],direction='down',x=0,y=1.15,xanchor='left')],showlegend=False)
    add(fig,'01 / Conversion funnel','Select a cafeteria site in the chart. Each stage counts unique sessions; no repeated-event inflation.',True)
    d=read('daily_kpis'); fig=px.line(d,x='session_date',y='completed_orders',labels={'session_date':'Date','completed_orders':'Completed orders'}); fig.update_xaxes(rangeslider_visible=True); add(fig,'02 / Daily order volume','Drag the date range slider to investigate daily demand.',True)
    m=read('monthly_kpis'); fig=px.bar(m,x='month_start',y='active_users',labels={'month_start':'Month','active_users':'Monthly active users'}); add(fig,'03 / Monthly active users','Distinct users opening the app in each calendar month.')
    c=read('cohort_retention'); pivot=c.pivot(index='cohort_month',columns='month_number',values='retention_pct'); fig=go.Figure(go.Heatmap(z=pivot.values.tolist(),x=[f'M{x}' for x in pivot.columns],y=pivot.index.tolist(),zmin=0,zmax=100,colorscale='Teal',text=[[f'{x:.1f}%' if pd.notna(x) else '' for x in row] for row in pivot.values],texttemplate='%{text}',hovertemplate='%{y}, %{x}: %{z:.2f}%<extra></extra>',hoverongaps=False)); fig.update_yaxes(autorange='reversed'); add(fig,'04 / Monthly order retention','Cohorts start in the first completed-order month; future periods remain blank.')
    r=read('rfm_scores').segment.value_counts().rename_axis('segment').reset_index(name='users'); add(px.bar(r,x='users',y='segment',orientation='h',labels={'users':'Ordering users','segment':''}),'05 / RFM segments','Recency, frequency and monetary quintiles; rules are documented.')
    h=read('hourly_demand'); add(px.bar(h,x='hour',y='completed_orders',labels={'hour':'Hour of day (IST)','completed_orders':'Completed orders'}),'06 / Peak-hour demand','Use volume by session start hour to plan kitchen capacity.')
    v=read('vendor_performance'); fig=px.scatter(v,x='avg_prep_minutes',y='cancellation_pct',size='completed_orders',color='site_name',hover_name='vendor_name',labels={'avg_prep_minutes':'Mean prep (minutes)','cancellation_pct':'Cancellation %','site_name':'Site'}); add(fig,'07 / Vendor operations','Bubble size = completed orders; association is not causal.',True)
    p=read('weekly_site_kpis'); add(px.line(p,x='week_start',y='payment_failure_pct',color='site_name',labels={'week_start':'Week starting Monday','payment_failure_pct':'Failure %','site_name':'Site'}),'08 / Payment health','Click a site in the legend to isolate it; first and final weeks are partial.',True)
    a=read('incident_comparison'); a=a[a.site_name=='Maple Business Centre']; add(px.bar(a,x='device',y='failure_pct',color='period',barmode='group',hover_data=['submitted_orders','failures'],labels={'failure_pct':'Payment failure %','device':'Device','period':'Week'}),'09 / Incident drill-down','Maple Business Centre: 4–10 May vs 11–17 May 2026.')
    n=read('preorder_adoption'); add(px.line(n,x='month_start',y='adoption_pct',markers=True,labels={'adoption_pct':'Preorder share %','month_start':'Month'}),'10 / Feature adoption','Preorders as a share of completed orders.')
    q=read('menu_performance').head(8); add(px.bar(q.sort_values('gmv_inr'),x='gmv_inr',y='item_name',orientation='h',labels={'gmv_inr':'Completed GMV (INR)','item_name':''}),'11 / Top menu items','Top eight items across cafeterias by gross basket value.')
    a=read('first_order_activation'); add(px.bar(a,x='signup_month',y='activation_pct',hover_data=['signups','activated_users'],labels={'signup_month':'Signup month','activation_pct':'Activation %'}),'12 / First-order activation','Share of signups placing at least one completed order by the dataset cutoff.')
    anomaly=read('weekly_payment_anomaly').iloc[0]; drop=f.loc[f.dropoff_sessions.idxmax()]
    metrics=[('Completed orders',f'{int(k.completed_orders):,}'),('Gross order value',f'₹{k.gmv_inr/100000:,.2f} lakh'),('Average order value',f'₹{k.aov_inr:,.2f}'),('Session conversion',f'{k.conversion_pct:.2f}%'),('Active users',f'{int(k.active_users):,}'),('Payment failure',f'{k.payment_failure_pct:.2f}%'),('Cancellation rate',f'{k.cancellation_pct:.2f}%'),('Repeat purchasers',f'{rep.repeat_user_pct:.2f}%')]
    cards=''.join(f'<div class="metric"><span>{a}</span><strong>{b}</strong></div>' for a,b in metrics)
    css='''*{box-sizing:border-box}body{margin:0;background:#f0f5f4;color:#1c3540;font-family:Arial,sans-serif}header{background:#103b3d;color:white;padding:30px max(24px,calc((100vw - 1200px)/2));}header h1{font-size:38px;margin:10px 0}header p{color:#cce5dd;margin:6px 0}.tag{font-size:12px;letter-spacing:2px;text-transform:uppercase}main{max-width:1240px;margin:auto;padding:24px}h2{font-size:22px;margin:24px 0 12px}.metrics{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}.metric,.panel{background:white;border:1px solid #dce7e4;border-radius:12px;padding:18px}.metric span{font-size:13px;color:#52676a;display:block}.metric strong{font-size:25px;display:block;margin-top:8px}.grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:14px}.wide{grid-column:1/-1}.panel h3{margin:0 0 6px;font-size:18px}.panel p{font-size:13px;margin:0;color:#5a6c71}.insight{border-left:4px solid #147d73;background:#e4f1ed;padding:16px;line-height:1.5;border-radius:6px;margin-top:16px}.foot{font-size:13px;color:#52676a;margin:24px 0}a{color:#147d73} @media(max-width:740px){.metrics{grid-template-columns:repeat(2,1fr)}.grid{grid-template-columns:1fr}.wide{grid-column:auto}.metric strong{font-size:21px}main{padding:12px}}'''
    doc=f'''<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>MealMetrics | Product Analytics</title><style>{css}</style><script>{get_plotlyjs()}</script></head><body><header><div class="tag">Portfolio case study / Synthetic dataset</div><h1>MealMetrics</h1><p>Food ordering &amp; cafeteria product analytics</p><p>01 Jan – 30 Jun 2026 · 5 fictional sites · Offline interactive report</p></header><main><h2>Product health overview</h2><div class="metrics">{cards}</div><div class="insight"><b>Decision brief:</b> Largest funnel loss: {html.escape(drop.event_name.replace('_',' '))}, {int(drop.dropoff_sessions):,} sessions. The largest eligible weekly payment spike was {html.escape(anomaly.site_name)} / {anomaly.device}: {anomaly.prior_pct:.2f}% → {anomaly.failure_pct:.2f}%. Prioritize gateway investigation and menu-to-cart friction.</div><h2>Explore the analysis</h2><div class="grid">{''.join(charts)}</div><p class="foot">All values are computed from synthetic records. GMV is gross completed basket value, not company revenue. Dashboard metrics represent the full period except chart-level controls. See reports/business_recommendations.md and docs/metrics.md for methodology.</p></main></body></html>'''
    out.write_text(doc,encoding='utf-8'); return out

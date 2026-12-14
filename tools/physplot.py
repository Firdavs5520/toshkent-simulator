# Mashina fizikasi grafiklari: tests/unit/vehicle/telemetry_vehicle_dyn.gd CSV (eski /tmp/tel_old.csv, yangi /tmp/tel_new.csv) -> PNG.
import csv,collections,matplotlib
matplotlib.use('Agg'); import matplotlib.pyplot as plt
def load(fn):
  g=collections.defaultdict(list)
  for x in csv.DictReader(open(fn)): g[(x['test'],x['car'])].append(x)
  return g
o=load('/tmp/tel_old.csv'); n=load('/tmp/tel_new.csv')
tests=[('ramp_steer','Rulni sekin to\'liq burish, 54 km/s','ay'),('step_steer','Keskin rul, 90 km/s','yaw'),('brake_in_turn','Burilishda to\'liq tormoz (2 s dan)','slip'),('slalom','Ilon izi (slalom), 72 km/s','slip')]
fig,ax=plt.subplots(2,2,figsize=(13,8),dpi=110)
lab={'ay':'yon tezlanish, g','yaw':'burilish tezligi, rad/s','slip':'kuzov sirpanish burchagi, daraja'}
for a,(t,title,f) in zip(ax.flat,tests):
  for g,ls,nm in [(o,'--','oldin'),(n,'-','keyin')]:
    for car,c in [('Kobra','#1f6feb'),('Damoq','#d29922')]:
      r=g[(t,car)]
      y=[float(x[f])/(9.81 if f=='ay' else 1) for x in r]
      a.plot([float(x['t']) for x in r],y,ls,color=c,label=f'{car} {nm}')
  a.set_title(title); a.set_xlabel('vaqt, s'); a.set_ylabel(lab[f]); a.grid(alpha=.3); a.legend(fontsize=8)
fig.suptitle('Mashina fizikasi: oldin (punktir) va keyin (chiziq)')
fig.tight_layout(); fig.savefig('/tmp/phys_compare.png')
import math
fig,a=plt.subplots(figsize=(7,4),dpi=110)
xs=[i/10 for i in range(0,400)]
B,C,E=13,1.5,0.2
f=lambda d,b: math.sin(C*math.atan(b*math.radians(d)-E*(b*math.radians(d)-math.atan(b*math.radians(d)))))
a.plot(xs,[f(x,B*0.85) for x in xs],label='old shina (Pacejka)'); a.plot(xs,[f(x,B*1.15) for x in xs],label='orqa shina (Pacejka)')
a.plot(xs,[1.0 for x in xs],'--',color='gray',label='oldingi model: sirpanish yo\'q, keskin chegara')
a.set_xlabel('sirpanish burchagi, daraja'); a.set_ylabel('ilashuv (yon kuch / yuk)'); a.grid(alpha=.3); a.legend(); a.set_title('Shina egri chizig\'i')
fig.tight_layout(); fig.savefig('/tmp/tyre_curve.png')

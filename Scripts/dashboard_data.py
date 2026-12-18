"""Build a private local dashboard snapshot from Apple Health export folders."""
import collections, csv, datetime as dt, glob, json, os, pathlib, statistics, sys
import xml.etree.ElementTree as ET
os.umask(0o077)
dest = pathlib.Path.home() / 'Library/Containers/local.healthlab.PersonalHealthLab/Data/Library/Application Support/dashboard-v1.json'
folders = [pathlib.Path(x) for x in sys.argv[1:]]
assert folders and dest.parent.is_dir()
metrics = dict(HeartRate='Pulse', HeartRateVariabilitySDNN='HRV', RestingHeartRate='Resting HR', RespiratoryRate='Respiration', OxygenSaturation='SpO₂', BodyMass='Body mass', BloodPressureSystolic='Systolic', BloodPressureDiastolic='Diastolic', AppleExerciseTime='Exercise', RunningPower='Power', VO2Max='VO₂ max', AppleSleepingBreathingDisturbances='Disturbances')
groups=collections.defaultdict(list)
seen=set()
sleep=collections.defaultdict(list)
ecgs={}
duplicates=0
for folder in folders:
    for _,r in ET.iterparse(folder/'export.xml'):
        if r.tag=='Record':
            a=r.attrib
            key=a['type'].split('Identifier')[-1]
            if key in metrics or key=='SleepAnalysis':
                identity=tuple(a.get(i) for i in ('type','sourceName','startDate','endDate','value','unit'))
                if identity in seen:
                    duplicates+=1
                else:
                    seen.add(identity)
                    day=a['startDate'][:10]
                    if key=='SleepAnalysis':
                        stage=a['value'].split('Analysis')[-1]
                        if stage.startswith('Asleep'):
                            start,end=[dt.datetime.strptime(a[k],'%Y-%m-%d %H:%M:%S %z') for k in ('startDate','endDate')]
                            night=(end+dt.timedelta(hours=12)).date().isoformat()
                            for label in ['Sleep',stage[6:]]:
                                sleep[label,night].append((start.timestamp(),end.timestamp()))
                    else:
                        groups[metrics[key],day].append(float(a['value'])*(100 if key=='OxygenSaturation' else 1))
        r.clear()
    for path in folder.glob('electrocardiograms/*.csv'):
        with path.open(encoding='utf-8-sig') as f:
            rows=list(csv.reader(f))
        if rows[7][1]=='512 hertz' and rows[11][1]=='µV':
            ecgs[rows[2][1]]=[float(row[0]) for row in rows[13:] if row]
data=collections.defaultdict(dict)
for (name,day),vals in groups.items():
    data[name][day]=sum(vals) if name=='Exercise' else statistics.mean(vals)
for (name,day),intervals in sleep.items():
    last=total=0
    for a,b in sorted(intervals):
        total+=max(0,b-max(a,last))
        last=max(last,b)
    data[name][day]=total/3600
tmp=dest.with_suffix('.tmp')
with tmp.open('w') as f:
    json.dump(dict(series=data,ecgs=ecgs),f,allow_nan=False)
tmp.replace(dest)
print(len(seen),duplicates,len(ecgs),{k:len(v) for k,v in data.items()})

#!/usr/bin/env python3
"""Turns results/raw into results/results.json and results/RESULTS.md (medians across runs)."""
import glob, json, os, re, statistics as st

RAW = os.path.join(os.path.dirname(__file__), '..', 'results', 'raw')
OUT = os.path.join(os.path.dirname(__file__), '..', 'results')
DUR = float(re.sub(r'\D', '', os.environ.get('DURATION', '60s')))
NAMES = {'octane': 'Laravel Octane (PHP 8.5, FrankenPHP)', 'rust': 'Laravel Rust 0.5', 'go': 'Laravel Go 0.5', 'dotnet': 'ASP.NET Core 10 (EF Core)'}
ORDER = ['octane', 'rust', 'go', 'dotnet']
WARM = float(re.sub(r'\D', '', os.environ.get('WARMUP', '20s')))
IMAGES = {'octane': 'bench/laravel-octane', 'rust': 'bench/laravel-rust', 'go': 'bench/laravel-go', 'dotnet': 'bench/dotnet'}
med = lambda xs: round(st.median(xs), 2) if xs else None

def warm_of(path):
    # bench.sh writes the warm-up used for each run next to its k6 summary.
    w = path.replace('.json', '.warmup')
    return float(re.sub(r'\D', '', open(w).read())) if os.path.exists(w) else WARM

def k6(path):
    m = json.load(open(path))['metrics']
    d = m['http_req_duration{scenario:measure}']['values']
    per = {n: m.get(f'http_req_duration{{scenario:measure,name:{n}}}', {}).get('values', {})
           for n in ('slots', 'venue', 'my_bookings', 'create_booking')}
    return {
        'rps': m['http_reqs{scenario:measure}']['values']['count'] / DUR,
        'warmup_rps': m.get('http_reqs{scenario:warmup}', {}).get('values', {}).get('count', 0) / warm_of(path),
        'p50': d['med'], 'p95': d['p(95)'], 'p99': d['p(99)'],
        'failed': m['http_req_failed{scenario:measure}']['values']['rate'],
        'checks': m['checks{scenario:measure}']['values']['rate'],
        'endpoints_p50': {k: v.get('med') for k, v in per.items()},
    }

def res(path):
    peak, avg, cpu = open(path).read().split()
    return {'peak_mb': float(peak), 'avg_mb': float(avg), 'cpu_cores': float(cpu)}

apps = sorted({os.path.basename(p).split('-')[0] for p in glob.glob(f'{RAW}/*.json')}, key=ORDER.index)
report = {}
for app in apps:
    r = {}
    for mode in ('throughput', 'latency'):
        runs = []
        for p in sorted(glob.glob(f'{RAW}/{app}-{mode}-*.json')):
            x = k6(p)
            rp = p.replace('.json', '.res')
            if os.path.exists(rp): x.update(res(rp))
            runs.append(x)
        keys = [k for k in runs[0] if k != 'endpoints_p50'] if runs else []
        r[mode] = {k: med([x[k] for x in runs if k in x]) for k in keys}
        if runs:
            r[mode]['endpoints_p50'] = {n: med([x['endpoints_p50'][n] for x in runs if x['endpoints_p50'][n] is not None]) for n in runs[0]['endpoints_p50']}
        r[mode]['runs'] = len(runs)
    r['coldstart_ms'] = med([float(open(p).read()) for p in glob.glob(f'{RAW}/{app}-coldstart-*.ms')])
    r['idle_mb'] = med([res(p)['avg_mb'] for p in glob.glob(f'{RAW}/{app}-idle-*.res')])
    r['throughput_runs_rps'] = [round(k6(p)['rps']) for p in sorted(glob.glob(f'{RAW}/{app}-throughput-*.json'))]
    r['warmup_runs_rps'] = [round(k6(p)['warmup_rps']) for p in sorted(glob.glob(f'{RAW}/{app}-throughput-*.json'))]
    r['warmup_s'] = med([warm_of(p) for p in glob.glob(f'{RAW}/{app}-throughput-*.json')])
    steady = [res(p) for p in sorted(glob.glob(f'{RAW}/{app}-steady-*.res'))]
    if steady:
        r['steady'] = {k: med([x[k] for x in steady]) for k in ('cpu_cores', 'avg_mb', 'peak_mb')}
        r['steady']['runs'] = len(steady)
    try:
        import subprocess
        size = int(subprocess.check_output(['docker', 'image', 'inspect', '-f', '{{.Size}}', IMAGES[app]]).strip())
        r['image_mb'] = round(size / 1e6)
    except Exception:
        r['image_mb'] = None
    report[app] = r

json.dump(report, open(f'{OUT}/results.json', 'w'), indent=2)
lines = ['# Results', '', 'Medians across runs. See README for the exact method and hardware.', '',
         '| | Max req/s | p50 at max (ms) | p99 at max (ms) | CPU at max (cores) | Peak memory at max (MB) |', '|---|---|---|---|---|---|']
for a, r in report.items():
    t = r['throughput']; lines.append(f"| {NAMES[a]} | {t['rps']:.0f} | {t['p50']:.1f} | {t['p99']:.1f} | {t['cpu_cores']:.2f} | {t['peak_mb']:.0f} |")
rate = os.environ.get('RATE', '100')
lines += ['', f'Fixed load of {rate} req/s:', '', '| | p50 (ms) | p95 (ms) | p99 (ms) | CPU (cores) | Memory (MB) | Idle memory (MB) | Cold start (ms) |', '|---|---|---|---|---|---|---|---|']
for a, r in report.items():
    l = r['latency']; lines.append(f"| {NAMES[a]} | {l['p50']:.2f} | {l['p95']:.2f} | {l['p99']:.2f} | {l['cpu_cores']:.3f} | {l['peak_mb']:.0f} | {r['idle_mb']:.0f} | {r['coldstart_ms']:.0f} |")
lines += ['', 'Max req/s in each of the runs: ' + '; '.join(f"{NAMES[a]} " + ', '.join(f'{x:,}' for x in r['throughput_runs_rps']) for a, r in report.items())]
lines += ['', 'Req/s during the warm-up of each max run: ' + '; '.join(f"{NAMES[a]} ({r['warmup_s']:.0f} s) " + ', '.join(f'{x:,}' for x in r['warmup_runs_rps']) for a, r in report.items())]
if any('steady' in r for r in report.values()):
    lines += ['', f'CPU and memory at {rate} req/s, sampled after the warm-up only (scripts/steady.sh):', '', '| | CPU (cores) | Average memory (MB) | Peak memory (MB) |', '|---|---|---|---|']
    for a, r in report.items():
        if 'steady' in r:
            x = r['steady']; lines.append(f"| {NAMES[a]} | {x['cpu_cores']:.3f} | {x['avg_mb']:.0f} | {x['peak_mb']:.0f} |")
lines += ['', 'Docker image size (uncompressed): ' + ', '.join(f"{NAMES[a]} {r['image_mb']} MB" for a, r in report.items() if r['image_mb'])
         ]
lines += ['', 'Failed requests (median share) at max load: ' + ', '.join(f"{NAMES[a]} {r['throughput']['failed']*100:.2f}%" for a, r in report.items())]
open(f'{OUT}/RESULTS.md', 'w').write('\n'.join(lines) + '\n')
print('\n'.join(lines))

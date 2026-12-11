import { readFileSync } from 'node:fs';

const [nativePath, flutterPath] = process.argv.slice(2);
if (!nativePath || !flutterPath) throw new Error('Usage: node compare.mjs native.json flutter.json');
const native = JSON.parse(readFileSync(nativePath, 'utf8'));
const flutter = JSON.parse(readFileSync(flutterPath, 'utf8'));
if (!native.host.startsWith('native-') || !flutter.host.startsWith('flutter-')) {
  throw new Error('Pass the native report first and the Flutter report second');
}
for (const run of [native, flutter]) {
  if (run.case.inspection_only) throw new Error('Static scene inspections are not benchmark comparisons');
  if (run.status !== 'complete') throw new Error(`Incomplete run: ${run.run_id}`);
  if (run.viewport_width_px_actual !== run.case.viewport_width_px || run.viewport_height_px_actual !== run.case.viewport_height_px) {
    throw new Error(`Viewport does not match case in ${run.host}`);
  }
}
for (const field of ['device_model', 'android_api', 'splatkit_version', 'scene_sha256_actual', 'duration_seconds_requested']) {
  if (native[field] !== flutter[field]) throw new Error(`Cannot compare mismatched ${field}`);
}
if (JSON.stringify(native.case) !== JSON.stringify(flutter.case)) throw new Error('Cases/settings differ');
const mean = values => values.length ? values.reduce((sum, value) => sum + value, 0) / values.length : null;
function summarize(run) {
  const route = run.samples.filter(sample => sample.phase === 'running');
  if (route.length === 0) throw new Error(`No route samples in ${run.run_id}`);
  const values = field => route.map(sample => sample[field]).filter(value =>
    Number.isFinite(value) && (field === 'sdk_fps' ? value >= 0 : value > 0));
  const pssMean = mean(values('pss_kb'));
  return {
    route_samples: route.length,
    unavailable_fps_samples: route.length - values('sdk_fps').length,
    sdk_fps_snapshot_mean: mean(values('sdk_fps')),
    gpu_ms_latest_sample_mean: mean(values('gpu_ms_latest')),
    route_pss_mib_mean: pssMean === null ? null : pssMean / 1024,
    observed_peak_pss_mib: Math.max(run.pss_kb_before_renderer, ...run.samples.map(sample => sample.pss_kb)) / 1024,
    load_to_first_gpu_frame_ms: run.load_to_first_gpu_frame_ms,
    start_battery_temperature_c: route[0]?.battery_temperature_tenths_c / 10,
    end_battery_temperature_c: route.at(-1)?.battery_temperature_tenths_c / 10,
    max_thermal_status: Math.max(...route.map(sample => sample.thermal_status)),
  };
}
const a = summarize(native);
const b = summarize(flutter);
const delta = Object.fromEntries(Object.keys(a).filter(key => typeof a[key] === 'number' && typeof b[key] === 'number').map(key => [key, b[key] - a[key]]));
console.log(JSON.stringify({
  device: native.device_model,
  case: native.case.id,
  native: a,
  flutter: b,
  flutter_minus_native: delta,
  interpretation: 'Preliminary matched-host comparison. SDK FPS is not verified whole-screen presentation; GPU values are sampled latest queries; memory peaks are observed 1 Hz PSS, not exact high-water. Review starting temperatures and repeat/alternate order before attributing differences to embedding.',
}, null, 2));

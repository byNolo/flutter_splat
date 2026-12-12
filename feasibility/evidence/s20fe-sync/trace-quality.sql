SELECT 'trace_span_seconds' AS metric, (end_ts-start_ts)/1e9 AS value FROM trace_bounds;
SELECT name,severity,value FROM stats WHERE value>0 AND (severity='data_loss' OR name LIKE '%overrun%' OR name LIKE '%drop%');
SELECT p.pid,t.tid,t.name,COUNT(*) AS n,ROUND(SUM(s.dur)/1e6,2) AS total_ms,ROUND(AVG(s.dur)/1e6,3) AS mean_ms FROM slice s JOIN thread_track tr ON tr.id=s.track_id JOIN thread t USING(utid) JOIN process p USING(upid) WHERE (p.name LIKE '%splat_flutter%' OR p.cmdline LIKE '%splat_flutter%') AND t.tid=p.pid AND s.name='waitForever' AND s.dur>=0 GROUP BY t.utid;

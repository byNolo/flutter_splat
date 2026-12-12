WITH waits AS (
 SELECT s.ts,s.dur,t.utid FROM slice s JOIN thread_track tr ON tr.id=s.track_id JOIN thread t USING(utid) JOIN process p USING(upid)
 WHERE (p.name LIKE '%splat_flutter%' OR p.cmdline LIKE '%splat_flutter%') AND t.tid=p.pid AND s.name='waitForever' AND s.dur>0
)
SELECT st.state,COUNT(*) AS overlapping_intervals,ROUND(SUM(MIN(st.ts+st.dur,w.ts+w.dur)-MAX(st.ts,w.ts))/1e6,3) AS overlap_ms
FROM waits w JOIN thread_state st ON st.utid=w.utid AND st.dur>0 AND st.ts<w.ts+w.dur AND st.ts+st.dur>w.ts
GROUP BY st.state ORDER BY overlap_ms DESC;

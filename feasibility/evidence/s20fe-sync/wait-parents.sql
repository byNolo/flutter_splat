SELECT t.name AS thread,s.name AS slice,COALESCE(pa.name,'') AS parent,COALESCE(gp.name,'') AS grandparent,COUNT(*) AS n,ROUND(AVG(s.dur)/1e6,3) AS mean_ms,ROUND(SUM(s.dur)/1e6,2) AS total_ms
FROM slice s JOIN thread_track tr ON tr.id=s.track_id JOIN thread t USING(utid) JOIN process p USING(upid)
LEFT JOIN slice pa ON s.parent_id=pa.id LEFT JOIN slice gp ON pa.parent_id=gp.id
WHERE (p.name LIKE '%splat_flutter%' OR p.cmdline LIKE '%splat_flutter%') AND s.dur>=0 AND s.name IN ('waitForever','queueBuffer','QueuePresentKHR','SplatKit wait for frame slot','AcquireNextImageKHR')
GROUP BY t.utid,s.name,pa.name,gp.name ORDER BY total_ms DESC LIMIT 25;

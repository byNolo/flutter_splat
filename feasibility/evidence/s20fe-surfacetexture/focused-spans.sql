SELECT t.name AS thread,s.name AS slice,COUNT(*) AS count,ROUND(SUM(s.dur)/1e6,2) AS total_ms,ROUND(AVG(s.dur)/1e6,3) AS mean_ms,ROUND(MAX(s.dur)/1e6,3) AS max_ms
FROM slice s JOIN thread_track tr ON s.track_id=tr.id JOIN thread t USING(utid) JOIN process p USING(upid)
WHERE (p.name LIKE '%splat_flutter%' OR p.cmdline LIKE '%splat_flutter%') AND s.dur>=0 AND (s.name IN ('waitForever','QueuePresentKHR','SplatKit wait for frame slot','AcquireNextImageKHR','eglSwapBuffers','dequeueBuffer') OR s.name LIKE '%updateTexImage%')
GROUP BY t.utid,s.name ORDER BY total_ms DESC;

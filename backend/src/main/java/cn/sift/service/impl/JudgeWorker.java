package cn.sift.service.impl;

import cn.sift.JudgeGateway;
import cn.sift.common.Core;
import cn.sift.mapper.JudgeMapper;
import java.io.IOException;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.*;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

@Service
public class JudgeWorker extends Core {
  private final JudgeMapper mapper;
  private final JudgeGateway gateway;
  private final ScoringService scoring;

  public JudgeWorker(JudgeMapper mapper, JudgeGateway gateway, ScoringService scoring) {
    this.mapper = mapper;
    this.gateway = gateway;
    this.scoring = scoring;
  }

  volatile boolean online;
  final ExecutorService workers = Executors.newFixedThreadPool(2);
  final Semaphore permits = new Semaphore(2);

  @jakarta.annotation.PreDestroy
  void stop() {
    workers.shutdownNow();
  }

  record Job(
      int id,
      int version,
      int attempt,
      int node,
      int pid,
      int cid,
      int lang,
      String source,
      int time,
      int memory) {}

  final Set<Job> running = ConcurrentHashMap.newKeySet();

  @Scheduled(fixedDelay = 10000)
  void heartbeat() {
    online = gateway.health();
    mapper.updateHeartbeat(online);
    if (!online) mapper.insertOfflineAlert();
  }

  @Scheduled(fixedDelay = 15000)
  void renew() {
    for (var j : running) mapper.renewLease(j.id, j.version, j.attempt, j.node);
    tx.executeWithoutResult(t -> mapper.recoverExpiredJobs());
  }

  @Scheduled(fixedDelay = 500)
  void poll() {
    if (!online || !permits.tryAcquire()) return;
    try {
      var job = tx.execute(t -> claim());
      if (job == null) {
        permits.release();
        return;
      }
      workers.execute(
          () -> {
            running.add(job);
            try {
              judge(job);
            } finally {
              running.remove(job);
              permits.release();
            }
          });
    } catch (RuntimeException e) {
      permits.release();
      throw e;
    }
  }

  Job claim() {
    var s = mapper.claimJob("Judge0");
    if (s == null) return null;
    return new Job(
        n(s, "id"),
        n(s, "version_no"),
        n(s, "attempt"),
        n(s, "node_id"),
        n(s, "problem_id"),
        n(s, "contest_id"),
        n(s, "lang"),
        s.get("submit_code_path").toString(),
        n(s, "time_ms"),
        n(s, "memory_mb"));
  }

  void judge(Job j) {
    var results = new LinkedHashMap<Integer, JudgeGateway.Result>();
    int verdict = 8;
    try {
      String source = read(j.source);
      long end = System.nanoTime() + Duration.ofMinutes(5).toNanos();
      for (var point : mapper.listCases(j.pid)) {
        if (System.nanoTime() > end) throw new IOException();
        var r =
            gateway.run(
                j.lang,
                source,
                read(point.get("input_path")),
                read(point.get("output_path")),
                j.time,
                j.memory);
        results.put(n(point, "id"), r);
        verdict = r.status();
        if (verdict != 0) break;
      }
    } catch (Exception e) {
      verdict = 8;
    }
    int state = verdict;
    tx.executeWithoutResult(t -> finish(j, results, state));
  }

  void finish(Job j, Map<Integer, JudgeGateway.Result> results, int verdict) {
    if (j.cid != 0) scoring.freeze(j.cid);
    var points =
        results.entrySet().stream()
            .map(
                entry -> {
                  var r = entry.getValue();
                  return map(
                      "caseId",
                      entry.getKey(),
                      "status",
                      r.status(),
                      "timeMs",
                      r.time(),
                      "memoryKb",
                      r.memory());
                })
            .toList();
    mapper.finishJob(j.id, j.version, j.attempt, j.node, verdict, encode(points));
  }
}

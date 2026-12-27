module storyboard_editor::async;

import storyboard_editor::util::logger;
import std::math;
import std::atomic::types;
import std::thread;
import std::thread::channel;
import std::thread::cpu;
import std::time;

faultdef JOB_CANCELLED;

interface Job {
    fn void? run();
    fn void complete(fault error);
}

struct JobEntry @private {
    Job job;
    JobGroup* group;
    fault error;
}

struct JobSystem {
    thread::ThreadPool pool;
    UnboundedChannel{JobEntry*}* finished;
}

fn void? JobSystem.init(&self) {
    int threads = math::clamp(cpu::native_cpu() - 1, 2, 8);
    UnboundedChannel{JobEntry*}*? channel = channel::create_unbounded{JobEntry*}(mem);
    if (catch excuse = channel) {
        logger::error("Failed to create unbounded channel | %s", excuse);
        return excuse~;
    }
    self.finished = channel;
    if (catch excuse = self.pool.init(mem, threads)) {
        logger::error("Failed to initialize ThreadPool | %s", excuse);
        return excuse~;
    }

    if (catch excuse = self.pool.prewarm(threads)) {
        logger::error("Failed to prewarm ThreadPool | %s", excuse);
        return excuse~;
    }
}

fn void JobSystem.deinit(&self) {
    self.pool.destroy();
    self.finished.destroy();
}

fn void JobSystem.update(&self, long budgetMs = 8) {
    Clock start = clock::now();
    while (try entry = self.finished.try_pop()) {
        completeEntry(entry);
        if ((clock::now() - start).to_ms() >= budgetMs) return;
    }
}

struct JobGroup {
    JobSystem* system;
    int pending;
    Atomic{bool} cancelled;
}

fn void JobGroup.init(&self, JobSystem* system) {
    *self = { .system = system };
}

fn void JobGroup.submit(&self, Job job) {
    JobEntry* entry = mem::new(JobEntry, { .job = job, .group = self });
    self.pending++;
    if (catch self.system.pool.add_task(&runEntry, entry)) runEntry(entry);
}

fn bool JobGroup.isDone(&self) => self.pending == 0;

fn void JobGroup.wait(&self) {
    while (self.pending > 0) completeEntry(self.system.finished.pop()!!);
}

fn void JobGroup.cancel(&self) {
    self.cancelled.store(true);
    self.wait();
    self.cancelled.store(false);
}

fn void runEntry(void* arg) @private {
    JobEntry* entry = arg;
    JobSystem* system = entry.group.system;

    if (entry.group.cancelled.load()) {
        entry.error = JOB_CANCELLED;
    } else {
        @pool() {
            if (catch excuse = entry.job.run()) entry.error = excuse;
        };
    }
    system.finished.push(entry)!!;
}

fn void completeEntry(JobEntry* entry) @private {
    if (entry.group.cancelled.load()) entry.error = JOB_CANCELLED;
    entry.job.complete(entry.error);
    entry.group.pending--;
    mem::free(entry.job);
    mem::free(entry);
}

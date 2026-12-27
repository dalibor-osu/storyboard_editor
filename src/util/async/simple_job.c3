module storyboard_editor::async::simple <Type>;

import storyboard_editor::async;

alias RunFn = fn void?(Type* data);
alias CompleteFn = fn void(Type* data, fault error);

struct SimpleJob (Job) {
    Type data;
    RunFn runFn;
    CompleteFn completeFn;
}

fn void? SimpleJob.run(&self) @dynamic => self.runFn(&self.data);
fn void SimpleJob.complete(&self, fault error) @dynamic => self.completeFn(&self.data, error);

fn void submitSimple(JobGroup* group, Type data, RunFn runFn, CompleteFn completeFn) {
    group.submit(mem::new(SimpleJob, { .data = data, .runFn = runFn, .completeFn = completeFn }));
}

module storyboard_editor::async;

import storyboard_editor::async::simple;

macro void JobGroup.@run(&self, data, #runFn, #completeFn) {
    simple::submitSimple{$Typeof(data)}(self, data, #runFn, #completeFn);
}

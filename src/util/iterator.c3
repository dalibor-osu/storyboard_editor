module storyboard_editor::util::iterator;

import std::io::path;
import std::io::file;
import storyboard_editor::util::logger;

excuse NO_MORE_ELEMENT;

struct ArrayIterator<Type> {
    Type[] array;
    int cursor;
}

fn void ArrayIterator.init(&self, Type[] array) {
    self.cursor = -1;
    self.array = array;
}

fn bool ArrayIterator.hasNext(&self) => (long)self.cursor + 1 < self.array.len;
fn bool ArrayIterator.hasStarted(&self) => self.cursor >= 0;
fn bool ArrayIterator.hasFinished(&self) => (long)self.cursor + 1 == self.array.len;

fn Type ArrayIterator.current(&self) => self.array[self.cursor];

fn Type? ArrayIterator.next(&self) {
    if (!self.hasNext()) {
        logger::error("No more elements in ArrayIterator");
        return NO_MORE_ELEMENT~;
    }

    self.cursor++;
    return self.array[self.cursor];
}

fn Type? ArrayIterator.peek(&self) {
    if (!self.hasNext()) {
        logger::error("No more elements in ArrayIterator");
        return NO_MORE_ELEMENT~;
    }

    return self.array[self.cursor + 1];
}

struct FileLineIterator {
    Path filePath;
    ArrayIterator{String} lines;
    String data;
}

fn void? FileLineIterator.init(&self, Path filePath) {
    char[]? data = file::load(mem, filePath);
    if (catch excuse = data) {
        logger::error("Failed to load file at path %s | %s", filePath, excuse.description);
        return excuse~;
    }

    self.data = (String)data;
    String[] lines = self.data.split(mem, "\n");
    self.lines.init(lines);
    self.filePath = filePath.copy(mem);
}

fn void FileLineIterator.deinit(&self) {
    self.filePath.free(mem);
    mem::free(self.lines.array);
    self.data.free(mem);
}

fn bool FileLineIterator.hasNext(&self) => self.lines.hasNext();
fn bool FileLineIterator.hasStarted(&self) => self.lines.hasStarted();
fn bool FileLineIterator.hasFinished(&self) => self.lines.hasFinished();
fn String? FileLineIterator.current(&self) => self.lines.current();
fn String? FileLineIterator.next(&self) => self.lines.next();
fn String? FileLineIterator.peek(&self) => self.lines.peek();

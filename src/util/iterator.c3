module storyboard_editor::util::iterator <Type>;

excuse NO_MORE_ELEMENT;

struct ArrayIterator {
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
    if (!self.hasNext()) return NO_MORE_ELEMENT~;
    self.cursor++;
    return self.array[self.cursor];
}

fn Type? ArrayIterator.peek(&self) {
    if (!self.hasNext()) return NO_MORE_ELEMENT~;
    return self.array[self.cursor + 1];
}

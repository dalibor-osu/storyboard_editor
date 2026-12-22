module std::collections::list <Type>;

fn Type? List.findFirst(&self, ElementPredicate predicate) {
    foreach (&item : self) {
        if (predicate(item)) return *item;
    }
    return NOT_FOUND~;
}

fn Type*? List.findFirstPointer(&self, ElementPredicate predicate) {
    foreach (&item : self) {
        if (predicate(item)) return item;
    }
    return NOT_FOUND~;
}

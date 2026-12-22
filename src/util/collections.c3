module storyboard_editor::util;

macro void @mapTo(in, out; @body(v)) {
    foreach (i, v : in) out[i] = @body(v);
}

macro void @map(in; @body(v)) {
    foreach (i, v : in) in[i] = @body(v);
}

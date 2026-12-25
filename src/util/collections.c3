module storyboard_editor::util;

import rl;
import std::collections::map;

alias TextureMap = HashMap{ulong, rl::Texture2D};

macro void @mapTo(in, out; @body(v)) {
    foreach (i, v : in) out[i] = @body(v);
}

macro void @map(in; @body(v)) {
    foreach (i, v : in) in[i] = @body(v);
}

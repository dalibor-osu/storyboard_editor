module storyboard_editor;

macro void @mapTo(in, out; @body(v))
{
	foreach (i, v : in) out[i] = @body(v);
}

macro void @map(in; @body(v))
{
	foreach (i, v : in) in[i] = @body(v);
}

struct Position
{
	float x;
	float y;
}

struct Color
{
	char r;
	char g;
	char b;
}

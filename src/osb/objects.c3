module osb;

import std::collections::list;
import storyboard_editor;

struct OsbObjectInfo
{
	Layer layer;
	Origin origin;
	String filePath;
	Position initPos;
}

struct OsbSprite
{
	OsbObjectInfo info;
}

struct OsbAnimation
{
	OsbObjectInfo info;
	uint frameCount;
	uint frameDelay;
	LoopType loopType;
}

struct OsbObject
{
	List{Command*}* commands;
	OsbObjectType type;
	union obj
	{
		OsbSprite sprite;
		OsbAnimation animation;
	}
}

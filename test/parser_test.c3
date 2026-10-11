module storyboard_editor_test;

import std::io::path;
import storyboard_editor;
import osb;

fn Storyboard* load(String fileName)
{
	return storyboard_editor::parse(path::tnew(fileName)!!)!!;
}

fn OsbObject* objectAt(Storyboard* storyboard, sz index)
{
	return storyboard.objects.get(index);
}

fn Command* commandAt(OsbObject* obj, sz index)
{
	return obj.commands.get(index);
}

fn void assertTimes(Command* command, CommandType type, Easing easing, long startTime, long endTime)
{
	test::eq(command.type, type);
	test::eq(command.easing, easing);
	test::eq(command.startTime, startTime);
	test::eq(command.endTime, endTime);
}

fn void test_parse_missing_file_returns_error() @test
{
	test::@error(storyboard_editor::parse(path::tnew("test/data/does_not_exist.osb")!!));
}

fn void test_parse_empty_storyboard() @test
{
	Storyboard* storyboard = load("test/data/empty.osb");
	test::eq(storyboard.objects.len(), 0);
}

fn void test_parse_sprites() @test
{
	Storyboard* storyboard = load("test/data/sprites.osb");
	test::eq(storyboard.objects.len(), 4);

	OsbObject* background = objectAt(storyboard, 0);
	test::eq(background.type, OsbObjectType.SPRITE);
	test::eq(background.obj.sprite.info.layer, Layer.BACKGROUND);
	test::eq(background.obj.sprite.info.origin, Origin.CENTRE);
	test::eq(background.obj.sprite.info.filePath, "sb/bg.jpg");
	test::eq(background.obj.sprite.info.initPos.x, 320.0f);
	test::eq(background.obj.sprite.info.initPos.y, 240.0f);
	test::eq(background.commands.len(), 1);

	OsbObject* fail = objectAt(storyboard, 1);
	test::eq(fail.obj.sprite.info.layer, Layer.FAIL);
	test::eq(fail.obj.sprite.info.origin, Origin.TOP_LEFT);
	test::eq(fail.obj.sprite.info.filePath, "sb/fail.png");

	OsbObject* pass = objectAt(storyboard, 2);
	test::eq(pass.obj.sprite.info.layer, Layer.PASS);
	test::eq(pass.obj.sprite.info.origin, Origin.BOTTOM_RIGHT);

	OsbObject* foreground = objectAt(storyboard, 3);
	test::eq(foreground.obj.sprite.info.layer, Layer.FOREGROUND);
	test::eq(foreground.obj.sprite.info.origin, Origin.CENTRE_LEFT);
	test::eq_approx(foreground.obj.sprite.info.initPos.x, -10.5);
	test::eq_approx(foreground.obj.sprite.info.initPos.y, 120.25);
	test::eq(foreground.commands.len(), 2);
}

fn void test_parse_animations() @test
{
	Storyboard* storyboard = load("test/data/animations.osb");
	test::eq(storyboard.objects.len(), 2);

	OsbObject* loop = objectAt(storyboard, 0);
	test::eq(loop.type, OsbObjectType.ANIMATION);
	test::eq(loop.obj.animation.info.layer, Layer.FOREGROUND);
	test::eq(loop.obj.animation.info.origin, Origin.CENTRE);
	test::eq(loop.obj.animation.info.filePath, "sb/anim/loop.png");
	test::eq(loop.obj.animation.frameCount, (uint)4);
	test::eq(loop.obj.animation.frameDelay, (uint)100);
	test::eq(loop.obj.animation.loopType, LoopType.LOOP_FOREVER);
	test::eq(loop.commands.len(), 1);

	OsbObject* once = objectAt(storyboard, 1);
	test::eq(once.type, OsbObjectType.ANIMATION);
	test::eq(once.obj.animation.info.layer, Layer.PASS);
	test::eq(once.obj.animation.info.origin, Origin.BOTTOM_CENTRE);
	test::eq(once.obj.animation.frameCount, (uint)8);
	test::eq(once.obj.animation.frameDelay, (uint)50);
	test::eq(once.obj.animation.loopType, LoopType.LOOP_ONCE);
	test::eq(once.commands.len(), 1);
}

fn void test_parse_all_command_types() @test
{
	Storyboard* storyboard = load("test/data/commands.osb");
	test::eq(storyboard.objects.len(), 1);

	OsbObject* obj = objectAt(storyboard, 0);
	test::eq(obj.commands.len(), 11);

	Command* fade = commandAt(obj, 0);
	assertTimes(fade, CommandType.FADE, Easing.LINEAR, 100, 200);
	test::eq(fade.cmd.fade.startOpacity, 0.0f);
	test::eq(fade.cmd.fade.endOpacity, 1.0f);

	Command* move = commandAt(obj, 1);
	assertTimes(move, CommandType.MOVE, Easing.OUT, 100, 200);
	test::eq(move.cmd.move.startPosition.x, 0.0f);
	test::eq(move.cmd.move.startPosition.y, 10.0f);
	test::eq(move.cmd.move.endPosition.x, 20.0f);
	test::eq(move.cmd.move.endPosition.y, 30.0f);

	Command* moveX = commandAt(obj, 2);
	assertTimes(moveX, CommandType.MOVE_X, Easing.IN, 100, 200);
	test::eq(moveX.cmd.moveX.startX, 5.0f);
	test::eq(moveX.cmd.moveX.endX, 15.0f);

	Command* moveY = commandAt(obj, 3);
	assertTimes(moveY, CommandType.MOVE_Y, Easing.QUAD_IN, 100, 200);
	test::eq(moveY.cmd.moveY.startY, 25.0f);
	test::eq(moveY.cmd.moveY.endY, 35.0f);

	Command* scale = commandAt(obj, 4);
	assertTimes(scale, CommandType.SCALE, Easing.QUAD_OUT, 100, 200);
	test::eq(scale.cmd.scale.startScale, 0.5f);
	test::eq(scale.cmd.scale.endScale, 2.0f);

	Command* scaleVec = commandAt(obj, 5);
	assertTimes(scaleVec, CommandType.SCALE_VEC, Easing.QUAD_IN_OUT, 100, 200);
	test::eq(scaleVec.cmd.scaleVec.startScaleX, 1.0f);
	test::eq(scaleVec.cmd.scaleVec.startScaleY, 2.0f);
	test::eq(scaleVec.cmd.scaleVec.endScaleX, 3.0f);
	test::eq(scaleVec.cmd.scaleVec.endScaleY, 4.0f);

	Command* rotate = commandAt(obj, 6);
	assertTimes(rotate, CommandType.ROTATE, Easing.CUBIC_IN, 100, 200);
	test::eq(rotate.cmd.rotate.startRotation, 0.0f);
	test::eq_approx(rotate.cmd.rotate.endRotation, 3.1415, places: 4);

	Command* color = commandAt(obj, 7);
	assertTimes(color, CommandType.COLOR, Easing.CUBIC_OUT, 100, 200);
	test::eq(color.cmd.color.startColor.r, 255);
	test::eq(color.cmd.color.startColor.g, 128);
	test::eq(color.cmd.color.startColor.b, 0);
	test::eq(color.cmd.color.endColor.r, 0);
	test::eq(color.cmd.color.endColor.g, 64);
	test::eq(color.cmd.color.endColor.b, 255);

	Command* flipH = commandAt(obj, 8);
	assertTimes(flipH, CommandType.PARAMETER, Easing.LINEAR, 100, 200);
	test::eq(flipH.cmd.parameter.type, ParameterType.FLIP_HORIZONTAL);
	test::eq(commandAt(obj, 9).cmd.parameter.type, ParameterType.FLIP_VERTICAL);
	test::eq(commandAt(obj, 10).cmd.parameter.type, ParameterType.ADDITIVE_COLOR);
}

fn void test_parse_short_forms() @test
{
	Storyboard* storyboard = load("test/data/short_forms.osb");
	OsbObject* obj = objectAt(storyboard, 0);
	test::eq(obj.commands.len(), 4);

	Command* fade = commandAt(obj, 0);
	assertTimes(fade, CommandType.FADE, Easing.LINEAR, 500, 500);
	test::eq(fade.cmd.fade.startOpacity, 0.5f);
	test::eq(fade.cmd.fade.endOpacity, 0.5f);

	Command* move = commandAt(obj, 1);
	test::eq(move.cmd.move.startPosition.x, 100.0f);
	test::eq(move.cmd.move.startPosition.y, 200.0f);
	test::eq(move.cmd.move.endPosition.x, 100.0f);
	test::eq(move.cmd.move.endPosition.y, 200.0f);

	Command* color = commandAt(obj, 2);
	test::eq(color.cmd.color.startColor.r, 10);
	test::eq(color.cmd.color.startColor.g, 20);
	test::eq(color.cmd.color.startColor.b, 30);
	test::eq(color.cmd.color.endColor.r, 10);
	test::eq(color.cmd.color.endColor.g, 20);
	test::eq(color.cmd.color.endColor.b, 30);

	Command* scale = commandAt(obj, 3);
	assertTimes(scale, CommandType.SCALE, Easing.LINEAR, 1000, 2000);
	test::eq(scale.cmd.scale.startScale, 0.25f);
	test::eq(scale.cmd.scale.endScale, 0.75f);
}

fn void test_parse_sequences() @test
{
	Storyboard* storyboard = load("test/data/sequences.osb");
	OsbObject* obj = objectAt(storyboard, 0);
	test::eq(obj.commands.len(), 2 + 2 + 2 + 3);

	Command* fade1 = commandAt(obj, 0);
	assertTimes(fade1, CommandType.FADE, Easing.LINEAR, 1000, 1500);
	test::eq(fade1.cmd.fade.startOpacity, 0.0f);
	test::eq(fade1.cmd.fade.endOpacity, 1.0f);
	Command* fade2 = commandAt(obj, 1);
	assertTimes(fade2, CommandType.FADE, Easing.LINEAR, 1500, 2000);
	test::eq(fade2.cmd.fade.startOpacity, 1.0f);
	test::eq(fade2.cmd.fade.endOpacity, 0.0f);

	Command* move1 = commandAt(obj, 2);
	assertTimes(move1, CommandType.MOVE, Easing.LINEAR, 0, 100);
	test::eq(move1.cmd.move.startPosition.x, 0.0f);
	test::eq(move1.cmd.move.endPosition.x, 10.0f);
	Command* move2 = commandAt(obj, 3);
	assertTimes(move2, CommandType.MOVE, Easing.LINEAR, 100, 200);
	test::eq(move2.cmd.move.startPosition.y, 10.0f);
	test::eq(move2.cmd.move.endPosition.x, 20.0f);
	test::eq(move2.cmd.move.endPosition.y, 20.0f);

	Command* color1 = commandAt(obj, 4);
	assertTimes(color1, CommandType.COLOR, Easing.LINEAR, 0, 200);
	test::eq(color1.cmd.color.startColor.r, 255);
	test::eq(color1.cmd.color.endColor.g, 255);
	Command* color2 = commandAt(obj, 5);
	assertTimes(color2, CommandType.COLOR, Easing.LINEAR, 200, 400);
	test::eq(color2.cmd.color.startColor.g, 255);
	test::eq(color2.cmd.color.endColor.b, 255);

	assertTimes(commandAt(obj, 6), CommandType.MOVE_X, Easing.LINEAR, 0, 50);
	assertTimes(commandAt(obj, 7), CommandType.MOVE_X, Easing.LINEAR, 50, 100);
	Command* moveX3 = commandAt(obj, 8);
	assertTimes(moveX3, CommandType.MOVE_X, Easing.LINEAR, 100, 150);
	test::eq(moveX3.cmd.moveX.startX, 3.0f);
	test::eq(moveX3.cmd.moveX.endX, 4.0f);
}

fn void test_parse_crlf_line_endings() @test
{
	Storyboard* storyboard = load("test/data/crlf.osb");
	test::eq(storyboard.objects.len(), 1);

	OsbObject* obj = objectAt(storyboard, 0);
	test::eq(obj.obj.sprite.info.filePath, "sb/bg.jpg");
	test::eq(obj.commands.len(), 1);
	test::eq(commandAt(obj, 0).cmd.fade.endOpacity, 1.0f);
}

fn void test_parse_command_before_object_returns_error() @test
{
	test::@error(storyboard_editor::parse(path::tnew("test/data/invalid_command_before_object.osb")!!), storyboard_editor::PARSER_ERROR);
}

fn void test_parse_unknown_object_type_returns_error() @test
{
	test::@error(storyboard_editor::parse(path::tnew("test/data/invalid_object_type.osb")!!), storyboard_editor::PARSER_ERROR);
}

fn void test_parse_unknown_layer_returns_error() @test
{
	test::@error(storyboard_editor::parse(path::tnew("test/data/invalid_layer.osb")!!), storyboard_editor::PARSER_ERROR);
}

fn void test_parse_unknown_command_returns_error() @test
{
	test::@error(storyboard_editor::parse(path::tnew("test/data/invalid_command.osb")!!), storyboard_editor::PARSER_ERROR);
}

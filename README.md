# Storyboard editor

App that will mostly like end up being an editor for osu! storyboards. Early dev.

## What it does

The app can currently parse and render (most) osu! storyboards. No editing features are implemented yet.

## How to run

- Have [C3](https://c3-lang.org/) installed (0.8.7)
- Clone repo
- Build the app: `c3c build -O3`
- Run the app with path to a mapset as a first argument. This should work from the repo root when the app is built: `./build/storyboard_editor test_storyboards/dj_mag/`

You can just run this to do everything at once:

```bash
git clone https://github.com/dalibor-osu/storyboard_editor.git && cd storyboard_editor && c3c build -O3 && ./build/storyboard_editor ./test_storyboards/dj_mag/
```

Currently works only on windows because I had to build my own config of raylib.

## References

I used some storyboards/mapsets I like for testing and they are located under `test_storyboards`. Shout out to these:

- [true DJ MAG top ranker's song Zenpen (katagiri Remix)](https://osu.ppy.sh/beatmapsets/1357624#osu/2809623) by [Nathan](https://osu.ppy.sh/users/4785223), storyboard by [Tommy Phelps](https://osu.ppy.sh/users/10974581)
- [world.execute(me);](https://osu.ppy.sh/beatmapsets/470977#osu/1006822) by [Exile-](https://osu.ppy.sh/users/2559349)
- [Rererepeat](https://osu.ppy.sh/beatmapsets/1589017#osu/3245624) by [n0ah](https://osu.ppy.sh/users/3086393), storyboard by me lol

Other stuff:

- [raylib](https://www.raylib.com/) - library the whole rendering runs on
- [raylib.c3l](https://github.com/NexushasTaken/raylib.c3l) by [Nexus](https://github.com/NexushasTaken) - raylib bindings lib for C3

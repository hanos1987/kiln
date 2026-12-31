# Kiln

Kiln makes 3D models from small programs. You write a few lines of [VIBE](https://github.com/hanos1987/vibe) that say which shapes to use, where they go and how they're painted. Kiln builds the model, draws pictures of it from five sides, describes it in words, and saves a `.glb` file that you can open in Blender or a web viewer.

You can write the programs yourself, or have an AI do it.

![The picture sheet Kiln drew for the mug example](docs/mug-sheet.png)

## Give this to your AI agent

If you use an AI agent that can run commands on your computer, paste this and change the last few words:

```text
Clone https://github.com/hanos1987/vibe and https://github.com/hanos1987/kiln next to each other in this folder, read kiln/AGENTS.md and follow it, build the mug example and show me the picture, then make me a 3D model of a wooden stool.
```

[AGENTS.md](AGENTS.md) tells the agent how to check your computer, build a model, look at the picture and improve it. It's told to ask you before it installs anything. On Windows and Mac it also asks before it downloads VIBE's compiler.

## Install it yourself

Kiln runs on Linux and Windows with a 64-bit Intel or AMD processor (x86-64), and on Macs with an Intel processor or an Apple chip. It needs VIBE 0.6.0 or newer.

**On Windows or a Mac**, type the commands under [Windows](AGENTS.md#windows) or [Mac](AGENTS.md#mac). They get VIBE's compiler, get Kiln, and build the mug.

**On Linux** you only need `git`. Put the two folders next to each other:

```sh
git clone https://github.com/hanos1987/vibe
git clone https://github.com/hanos1987/kiln
cd kiln
./kiln build examples/mug.vibe
```

The first run also builds the VIBE compiler and the `kiln` command, so it takes a little longer.

It prints a description of the mug in words, and you'll get two files in the `out` folder:

- `mug.glb` is the model.
- `mug-sheet.png` is the sheet of pictures.

If VIBE is somewhere else, set `KILN_VIBEC` to the full path of its `vibec` file (`bin\vibec.exe` on Windows).

## The examples

| File | What it shows |
|---|---|
| [mug.vibe](examples/mug.vibe) | a cup and handle melted into one shape, with a dripping two-color glaze |
| [lantern.vibe](examples/lantern.vibe) | spun brass parts, bent wire, and a candle flame that gives light |
| [dragon.vibe](examples/dragon.vibe) | a toy creature blended from simple round shapes |
| [stool.vibe](examples/stool.vibe) | legs and rails placed by where they join |

![The picture sheet for the lantern example](docs/lantern-sheet.png)

![The picture sheet for the dragon example](docs/dragon-sheet.png)

## Make your own

Save this as `block.vibe`:

```text
<<"kiln.vibe"

@ model (k *%Kiln) v {
  $ red s64 = k.paint(0xC8412E, 0.4)
  $ iron s64 = k.metal(0x8A8D90, 0.35)
  k.part("block", mesh_rbox(60.0, 40.0, 30.0, 4.0, 3), red)
  $~ knob %Mesh = mesh_sphere(8.0, 32, 16)
  mesh_move(&knob, 0.0, 0.0, 29.0)
  k.part("knob", knob, iron)
}
```

Then run `./kiln build block.vibe` (on Windows, `.\kiln.cmd build block.vibe`).

- `k.paint` takes a color and a roughness, from 0 (shiny) to 1 (dull). `k.metal` does the same for metal.
- `mesh_rbox` makes a box with rounded edges: 60 mm wide, 40 deep and 30 high, with a 4 mm rounding.
- `mesh_move` lifts the knob 29 mm so it sits in the top of the block.
- `k.part` gives a shape a name and a paint, and adds it to the model.

Sizes are in millimeters, and up is +Z. [GUIDE.md](GUIDE.md) lists the shapes and paints on one page.

You don't have to work out where parts meet. `k.place(k.bottom(knob, 0.0, 0.0), k.side(cup, 0.0, 0.5), SINK)` puts a knob on the side of a cup, halfway up, and sinks it 1 mm into the surface. Other calls make a handle between two spots, repeat a part round a circle and mirror it. See [Joining parts](GUIDE.md#joining-parts).

## Using an AI chat

If your AI can't run commands, give it `GUIDE.md` and one file from `examples`, then say what you want: "Write a Kiln program for a wooden stool." Save its answer as a `.vibe` file and build it. If there's an error or the picture looks wrong, paste the error or the description, or show it the sheet, and ask for a fix.

Read a program before you run it, as you would any script from the internet. Kiln limits the time, memory and file size a build can use, but the program can still read and change your files.

## The description

Not every AI can see pictures, so each build also says in words what it made: the size and place of each part, which parts overlap, touch or miss each other and by how many millimeters, how well left matches right, and whether the model would stand or tip over. These lines are from the lantern:

```text
  meets      dish: overlaps candle by about 2.0 mm
  floating   nothing: every piece is joined, directly or through others, to one on the floor
```

A part that hangs in the air gets a line that starts with `FLOATING`. The distances are measured between the surfaces themselves. The depth of an overlap is a close estimate. The balance check takes every part as the same solid material. [GUIDE.md](GUIDE.md) explains each line.

## Options

| Option | What it does |
|---|---|
| `--out DIR` | puts the files in another folder |
| `--large` | also draws one picture at 1024 x 1024 |
| `--no-pictures` | writes only the `.glb` and prints the description, which is much quicker |
| `--full` | keeps every triangle of a solid. Without it, Kiln joins triangles where the shape and color hardly change, for a smaller file |
| `--time S` | stops the build after S seconds (120 unless you change it) |
| `--memory MB` | sets the most memory it can use (2048 unless you change it) |
| `--cores N` | sets how many processor cores it uses (4 unless you change it) |

## What doesn't work yet

- There's no version for Linux on ARM.
- On Windows it can't limit the size of the files a program writes. On a Mac it checks the memory about 100 times a second, so a program can go over the limit for a moment.
- It only saves `.glb` files.
- There are no picture textures. A color can change from place to place (`k.tint`), but it's stored on the model's points, so fine detail needs more triangles.
- Models don't move. There are no bones or animation.

## Tests

```sh
sh tests/run.sh
```

On Windows, with Python: `python tests\run_windows.py`.

If you have the [Khronos glTF validator](https://github.com/KhronosGroup/glTF-Validator), put `gltf_validator` on your `PATH` or set `KILN_GLTF_VALIDATOR` to its full path, and the tests will also run it on every example.

## License

MIT. See [LICENSE](LICENSE).

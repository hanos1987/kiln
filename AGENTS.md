# For AI agents: set up Kiln and make a model

You're probably here because someone asked you to make a 3D model with Kiln. You write a short VIBE program, Kiln builds it, and you look at the picture and improve it. This page takes you from an empty folder to a finished model.

**Ask the person before you install anything or use admin rights (`sudo`, or "Run as administrator").** Kiln needs neither on a Linux computer that already has `git`.

## 1. Check the computer

Run `uname -sm` and `git --version`.

| What you find | What to do |
|---|---|
| `Linux x86_64`, and git answers | go to step 2 |
| Linux, but no git | ask the person if you may install it (on Ubuntu: `sudo apt install git`) |
| Windows (no `uname`, or it says MINGW or MSYS) | do "Windows" below instead of step 2 |
| a Mac (`Darwin`) | do "Mac" below instead of step 2 |
| Linux on ARM (`aarch64`) | stop and tell the person Kiln doesn't support it yet |

## 2. Get both repos, side by side

```sh
git clone https://github.com/hanos1987/vibe
git clone https://github.com/hanos1987/kiln
cd kiln
./kiln build examples/mug.vibe
```

The two folders must sit next to each other: Kiln looks for the compiler in `../vibe`. If either folder is already there, use it. The first build also builds the compiler, which took about 20 seconds on the computers we tried.

You should see a description of the mug in words, then `closed     3 of 3 parts`, and two new files: `out/mug.glb` (the model) and `out/mug-sheet.png` (the pictures). Show the person the picture.

## 3. Make the model they asked for

1. **Read [GUIDE.md](GUIDE.md) first.** VIBE isn't like other languages: there's no operator precedence and number types never mix. Then read the example closest to your task.
2. Write the program in a folder of its own, for example `mkdir -p my-models`, then `my-models/stool.vibe`.
   To put a handle on a cup or legs under a seat, use the calls in [Joining parts](GUIDE.md#joining-parts) instead of working out where things meet.
3. Build it: `./kiln build my-models/stool.vibe`. If it doesn't compile, each error gives the file, line and column. Fix those and build again.
4. **Open `out/stool-sheet.png` and look at it.** It shows the model from the front, the side, the back and the top, plus one large view. Add `--large` for one big picture, `out/stool.png`.
5. Write down what's wrong, fix it, and build again. Go through these every time:
   - Does it look like the real thing? Check the proportions before the details.
   - Does any part float, sink too deep or poke through another? The build prints this: fix every line that says `FLOATING`, then read the `meets` lines. Look at the back and the top too.
   - Do the printed sizes and places match what you meant? Does the `balance` line say it stands?
   - Is every part closed? Fix any line that says `warning`.
   - Are the edges softened, and do the colors and the shine suit the material?
6. Expect several rounds. The examples took about ten each.

If you can't open pictures, say so to the person. Work from the description the build prints instead. Add `--no-pictures` to save the time it takes to draw them, and leave it off for the last build so the person gets the picture. [GUIDE.md](GUIDE.md#reading-the-description) explains each line. It doesn't cover color or shine, so ask them to look.

When you're done, give the person the picture and the path to the `.glb`, which opens in Blender. Tell them about anything that still looks off.

If a build is stopped for time or memory, look for an endless loop, then use bigger cells. `./kiln help` lists the options.

## Windows

Kiln needs VIBE's compiler, `vibec.exe`. It comes from [VIBE's download page](https://github.com/hanos1987/vibe/releases/tag/v0.6.1) and isn't signed, so ask the person first. Then type this in PowerShell, in the folder where `kiln` should go:

```powershell
irm https://raw.githubusercontent.com/hanos1987/vibe/v0.6.1/install.ps1 | iex
git clone https://github.com/hanos1987/kiln
cd kiln
$env:KILN_VIBEC = "$env:LOCALAPPDATA\Programs\vibe\bin\vibec.exe"
.\kiln.cmd build examples\mug.vibe
```

The first line gets the compiler, checks its checksum and puts it in `%LOCALAPPDATA%\Programs\vibe`. It doesn't need administrator rights. Set `KILN_VIBEC` again in every new window. Where this page says `./kiln`, type `.\kiln.cmd`.

If Windows says Smart App Control blocked it, tell the person to leave that on, and use Ubuntu on Windows (WSL):

1. They open the Start menu, type PowerShell, right-click it, choose "Run as administrator", run `wsl --install -d Ubuntu`, and restart the computer if Windows asks for it.
2. They open Ubuntu from the Start menu and make up a user name and a password. If Windows says virtualization is off, [Microsoft's page](https://learn.microsoft.com/windows/wsl/install) has help.
3. Do step 2 and step 3 inside Ubuntu, starting with `cd ~`. Clone there too: Windows' own git can change the line endings, and then `./kiln` won't start. `explorer.exe out` opens the results in a Windows folder.

## Mac

Kiln needs VIBE's compiler, `vibec`. It comes from [VIBE's download page](https://github.com/hanos1987/vibe/releases/tag/v0.6.1) and isn't registered with Apple, so ask the person first. Then type this in Terminal:

```sh
git clone -b v0.6.1 https://github.com/hanos1987/vibe
git clone https://github.com/hanos1987/kiln
mkdir -p vibe/bin
curl -fL -o vibe/bin/vibec https://github.com/hanos1987/vibe/releases/download/v0.6.1/vibec-macos
curl -fL https://github.com/hanos1987/vibe/releases/download/v0.6.1/SHA256SUMS.txt
shasum -a 256 vibe/bin/vibec
```

The number `shasum` prints must be the one next to `vibec-macos` in the list above it. If it isn't, delete the file and stop. If it is, go on:

```sh
chmod +x vibe/bin/vibec
cd kiln
./kiln build examples/mug.vibe
```

## Safety

A Kiln program can read and change files, like any other program. Kiln limits its time, memory and file size (not the file size on Windows), and nothing else. Read a program from someone else before you build it.

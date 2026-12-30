# Writing Kiln programs

One page for an AI (or a person) that has to write a model. A Kiln program is a VIBE file with one function, `model`. Build it with `./kiln build name.vibe` (add `--large` for one big picture), read the description it prints, look at `out/name-sheet.png` if you can see pictures, fix one thing, and build again.

```text
<<"kiln.vibe"

; a cup with a brass ball beside it
@ model (k *%Kiln) v {
  $ clay s64 = k.paint(0xB5532F, 0.45)
  $ brass s64 = k.metal(0xC9A24B, 0.3)
  ; profile: r, z pairs. Up the outside, over the rim, down the inside
  $ cup [14]f32 = [0.0, 0.0,  30.0, 0.0,  38.0, 8.0,  40.0, 70.0,  36.0, 70.0,  34.0, 10.0,  0.0, 6.0]
  k.part("cup", mesh_lathe(&cup[0], 7, 64), clay)
  $~ ball %Mesh = mesh_sphere(9.0, 48, 24)
  mesh_move(&ball, 60.0, -20.0, 0.0)
  k.part("ball", ball, brass)
}
```

## VIBE in short

- One statement a line. `;` starts a comment. `$ x s64 = 1` is fixed, `$~ x s64 = 1` can change. `x = 2` or `x += 2` changes it.
- Types: `s64` whole number, `f64` and `f32` decimals, `b` true or false, `[8]f32` a list of 8.
- **There is no operator precedence.** `a + b * c` is an error: write `a + (b * c)`. Chains such as `a - b - c` need brackets too: `(a - b) - c`.
- **Number types never mix.** Convert by hand: `f32(x)`, `f64(i)`, `s64(y)`. Sizes in shape calls are `f32`; angles and paint values are `f64`. Plain numbers such as `2.0` fit either.
- If: `? a < b { } : { }`. Loop: `* i 0 n { }` runs i from 0 to n - 1. While: `* a < b { }`.
- Function: `@ leaf (x f64, n s64) f64 { ^ (x * f64(n)) }`. `^` returns. `v` means it returns nothing.
- Your own functions can take the model: `@ leg (k *%Kiln, x f32) v { ... }`, called as `leg(k, 20.0)`.
- `$~ q [27]f32` makes an empty list of 27; `q[0] = 2.0` sets one item. `&x` passes x so the call can change it. `-x` and `q[i + 1]` work as you'd expect. `sin(x)` and `cos(x)` take radians (`M_PI` is there); `sqrt`, `pow`, `fabs`, `fmin`, `fmax` work on `f64`.

## Space

Millimeters. +Z is up, the front faces -Y, +X is to the right in the front view. Shapes are centered in x and y and sit on the floor, with their lowest point at z = 0. A box goes from -w/2 to w/2, from -d/2 to d/2, and from 0 to h. A cylinder goes from 0 to h. A ball of radius r goes from 0 to 2r (a stretched one from 0 to 2rz), so to put its middle at height z, move it up by `z - r`. A torus lies flat and goes from 0 to 2r, with its middle at height r. Only `mesh_tube`, `sdf_capsule` and `sdf_rcone` go where their points say, and their round ends reach one radius past the end points.

## Way 1: meshes (few triangles, crisp edges)

Each call returns a `%Mesh`. Use `$~` if you'll move it.

| Call | Shape |
|---|---|
| `mesh_box(w, d, h)` | box |
| `mesh_rbox(w, d, h, r, seg)` | box with rounded edges; seg 2 to 4 |
| `mesh_cylinder(r, h, seg)` | cylinder |
| `mesh_cone(r0, r1, h, seg)` | cone; r1 is the top, 0 for a point |
| `mesh_sphere(r, seg, rings)` | ball |
| `mesh_ball(rx, ry, rz, seg)` | stretched ball |
| `mesh_torus(big, r, seg, sides)` | ring lying flat |
| `mesh_extrude(&xy[0], n, h)` | a flat outline of n x, y points, pulled up by h |
| `mesh_lathe(&rz[0], n, seg)` | a profile of n r, z points spun round Z: cups, bottles, legs. **It always lands on z = 0, whatever z values you typed**: lift it with `mesh_move`. Repeat the first point at the end for a ring with a hole |
| `mesh_tube(&xyz[0], n, &rad[0], seg, smooth)` | a round tube through n points, one radius each; the round ends add one radius to each end; smooth 6 gives a curve, 0 gives straight pieces |

Move them: `mesh_move(&m, x, y, z)`, `mesh_scale(&m, x, y, z)`, `mesh_rotate_x(&m, deg)`, `_y`, `_z`. Turning is about the origin, so **turn first, then move**. A turn of 90 degrees takes +Y to +Z with `rotate_x`, +Z to +X with `rotate_y`, and +X to +Y with `rotate_z`. Solids turn the same way. `mesh_copy(&m)` makes a second one, `mesh_mirror_x(&m)` flips left and right, and `mesh_append(&a, &b)` adds b to a so they share one part. Start with `$~ all %Mesh = mesh_new()` to collect copies in a loop.

## Way 2: solids (blended and cut shapes)

Build a tree of shapes from `$ s *%Sdf = &k.s`, then turn it into a part. Each call returns a shape's number, an `s64`: `$ a s64 = s.sdf_sphere(20.0)`. Use solids when pieces must melt together or be cut out.

- Shapes: `s.sdf_sphere(r)`, `s.sdf_box(w, d, h)`, `s.sdf_rbox(w, d, h, r)`, `s.sdf_cylinder(r, h)`, `s.sdf_rcylinder(r, h, edge)` (its edges rounded by `edge` mm: a seat, a knob, a wheel), `s.sdf_cone(r0, r1, h)`, `s.sdf_ellipsoid(rx, ry, rz)`, `s.sdf_torus(big, r)`, `s.sdf_capsule(ax, ay, az, bx, by, bz, r)`, `s.sdf_rcone(ax, ay, az, bx, by, bz, ra, rb)` (a limb that changes thickness).
- Spun: `s.sdf_lathe_m(&rz[0], n, &corner[0])` spins 2 to 16 r, z points round Z, from the axis at the bottom to the axis at the top. In the list `corner`, 1 keeps that point a corner and 0 rounds the line through it. A stool seat with beveled edges: `$ rz [12]f32 = [0.0, 0.0,  150.0, 0.0,  160.0, 10.0,  160.0, 26.0,  150.0, 36.0,  0.0, 36.0]` and `$ corner [6]u8 = [1, 1, 1, 1, 1, 1]`.
- Join and cut: `s.sdf_union(a, b)`, `s.sdf_smooth(a, b, blend)`, `s.sdf_diff(a, b)` (a with b cut out), `s.sdf_inter(a, b)`.
- Change: `s.sdf_move(a, x, y, z)`, `s.sdf_rotate_x(a, deg)`, `_y`, `_z`, `s.sdf_scale(a, k)`, `s.sdf_hollow(a, wall)`, `s.sdf_mirror_x(a)` (keeps the +X half and mirrors it), `s.sdf_noise(a, height, size, seed)` (bumps).
- Finish: `k.solid("body", node, paint, cell, tris)`. `cell` is the detail in mm: about 1/100 of the model's size is a good start. With 0 for `tris`, Kiln joins triangles on flat and gently curved areas and keeps them where the shape bends or the color changes; the surface moves by at most 1/10,000 of the part's longest side. A number such as 6000 keeps roughly that many instead. `./kiln build --full` keeps every triangle of the solids with 0. Set a tint before you move or copy a part: a solid tinted after that keeps every triangle.

## Joining parts

You can place a part by where it joins another one, instead of working out its numbers. Take a spot on each part, then put the spots together:

```text
<<"kiln.vibe"

; a cup with a handle, and four brass studs round it
@ model (k *%Kiln) v {
  $ clay s64 = k.paint(0xB5532F, 0.45)
  $ brass s64 = k.metal(0xC9A24B, 0.3)
  $ rz [14]f32 = [0.0, 0.0,  30.0, 0.0,  38.0, 8.0,  40.0, 70.0,  36.0, 70.0,  34.0, 10.0,  0.0, 6.0]
  $ cup s64 = k.part("cup", mesh_lathe(&rz[0], 7, 64), clay)
  k.bar("handle", k.side(cup, 0.0, 0.85), k.side(cup, 0.0, 0.25), 4.5, 26.0, SINK, clay)
  $ stud s64 = k.part("stud", mesh_cone(5.0, 3.0, 4.0, 32), brass)
  k.place(k.bottom(stud, 0.0, 0.0), k.side(cup, 45.0, 0.5), SINK)
  k.around(stud, cup, 4)
}
```

| Call | What it does |
|---|---|
| `k.side(part, deg, up)` | a spot on the side. `deg` goes round: 0 right, 90 back, 180 left, 270 front. `up` is 0.0 at the bottom and 1.0 at the top |
| `k.top(part, x, y)`, `k.bottom(part, x, y)` | the first surface seen from straight above or below, x and y mm from the part's middle |
| `k.place(a, c, sink)` | moves the part that spot a is on, so that a is `sink` mm under the surface at spot c. It also turns the part, so that the two surfaces face each other |
| `k.bar("name", a, c, r, bow, sink, paint)` | a round bar of radius r between two spots, sunk into both. `bow` is how far its middle bends outward, 0.0 for straight. Returns the bar's part number |
| `k.around(part, hub, n)` | makes copies until there are n, evenly round the middle of the part `hub`. Returns the first copy's number; the others follow it |
| `k.mirror(part, hub)` | a mirrored copy on the other side, left to right, of the middle of `hub`. Returns its number |

- Spots are on the real surface, not on a box round the part. The numbers in these calls are `f64`, except part numbers and n. `SINK` is 1 mm.
- Move the first part with `mesh_move` before you add it. Join the rest to it.
- Place a part before you copy it. Once a part has moved, take new spots on it.
- `k.top` of an open cup is the floor inside. Use an x offset to reach the rim. On a leaning part, `k.top` and `k.bottom` look at the middle of the space it takes up and can miss its end, so take those spots before you tilt it.
- On a round side, a flat end needs to sink deeper to hide its edge: about r * r / (2 * R) mm, for an end of radius r on a side of radius R.
- Tint and crease stay with the part. A tint gets x, y, z from where the part was when you added it, so its pattern moves and turns with the part, and every copy gets the same one. A straight bar has points only at its ends, so a tint won't show along it.
- If a spot can't be found, the build stops and names the part. A `warning` about the end of a part means that it sticks out, or goes through a thin wall.

## Paint

- `k.paint(0xRRGGBB, rough)`: glaze 0.15, plastic 0.4, wood 0.6, stone and cloth 0.9. `k.metal(0xRRGGBB, rough)`: polished 0.15, worn 0.5. `k.glow(0xRRGGBB, strength)`: lights, strength 2 to 8.
- `k.part` and `k.solid` return the part's number. `k.crease(p, deg)` sets which edges stay sharp (35 to start with; 20 for hard edges, 80 for blended solids).
- `k.tint(p, @f)` colors by place. `f` gets x, y, z in mm and returns a color. Color is kept on the mesh's points, and a plain `mesh_box` only has points at its 8 corners (a cylinder only on its two rims), so wood grain won't show on them. Make a tinted plank as a solid instead: `$ p s64 = k.solid("plank", s.sdf_rbox(300.0, 40.0, 20.0, 2.0), wood, 2.0, 0)`, then `k.tint(p, @grain)`. Fade edges over 2 mm or more, and for a tinted solid pick the detail with `cell` and pass 0 for `tris` (a set count can make long triangles that smear the color). `noise3(x, y, z, seed)` is smooth noise from -1 to 1, one bump per unit; `rgb_mix(a, b, t)` blends two colors, t from 0 to 1:

```text
@ grain (x f64, y f64, z f64) s64 {
  $ n f64 = noise3(x / 4.0, y / 4.0, z / 60.0, 7)
  ^ rgb_mix(0x8A5A33, 0xB98550, 0.5 + (0.5 * n))
}
```

## Reading the description

Each build prints what it made in words, so you can check a model without seeing it. Everything is in millimeters.

- `part`: name, size (x, y, z) and place. Parts with the same name and size share a line, such as `claw x6`. `40 pieces` means one part holds 40 shapes that don't share points.
- `meets`: what each part does to the ones near it; each pair is listed once. `overlaps by about 2.0 mm` means the deepest point of one surface is 2 mm inside the other. `touches` means less than 0.1 mm either way. `gap` is the true distance between the surfaces, listed up to 2 mm.
- **`FLOATING`: this part, or this piece of a part, isn't joined to anything that stands on the floor.** It gives the nearest thing and how far away it is. Fix these first, by moving the part until it sinks in 0.5 mm or more.
- `separate`: several things stand on the floor and don't meet. That's right for a cup with a ball beside it, and wrong for a table with a loose leg.
- `left-right`: how much of the surface matches when the model is mirrored at x = 0, and which parts don't. Expect under 100% for a mug with one handle.
- `balance`: whether it stands on a flat floor or tips, which way, and by how much. It's simple geometry that takes every part as the same solid material, so a heavy base or a hollow shell you didn't model isn't counted.
- `skipped`: the model has more than 10,000 loose pieces, or more than 20,000 pairs of pieces within 2 mm of each other, so `meets`, `floating` and `balance` are left out.

The description doesn't cover color, shine or how smooth a surface is.

## Making it look good

- Get the big shapes and proportions right first, then add detail. Look up real sizes.
- Real edges are never perfectly sharp: use `mesh_rbox`, or a small extra step in a lathe profile.
- Let parts sink 0.5 mm or more into each other. Two faces at exactly the same place flicker in viewers.
- Pick three to five colors, and vary the roughness between materials.
- Give each part a clear name. It becomes the object's name in Blender.
- Repeat with loops and small functions: four legs, twelve spokes, a row of bricks. Vary each copy a little.
- Read every warning. "Not closed" means a hole in a part. Then check the description for `FLOATING`, and the sheet for gaps seen from the back and the top.

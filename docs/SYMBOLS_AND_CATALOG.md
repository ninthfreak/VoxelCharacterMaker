# Symbols on clothes, and the catalog policies read from

Owner, 2026-12-31: a big symbol on the back, a small one on the pocket, or one on one or both shoulders; and "This is the type of thing
that should populate in our Archetype Policies on creation. A system that catalogs/advertises parameters about an object would be ideal."

**Symbols on clothes are stenciled** (owner, 2026-12-31, from pictures of three styles).

**All three steps are built**: the catalog (`core/catalog.gd`), symbols on clothes (`core/cloth_symbols.gd`, `ClothSymbols`; SPEC.md 7.7b), and symbols in policies
(2027-01-01).

## Symbols

- **The signs' icons**, by the same names (7.12), so that a job's logo is the same on its door and on its shirt.
- **Four places**: back, pocket (the wearer's left), left shoulder, right shoulder. Each can hold its own symbol.
- **The garment says which places it has** and in what color: a color role of its own, "symbol". So a palette, a region's too, colors it.
- **The person says which symbol**: on what they wear, `{"item", "palette", "symbols": {"back": "belt_man"}}`. One shirt serves every job.
- **How it is drawn**: as a face mask's painted picture is, a picture laid over the garment's own polygons. No new shape, and it bends with the
  cloth. One more mesh for a figure that has any, with a surface for each picture in each paint.
- **One rule for every body**: sizes are shares of the body's own shoulders and arm, the back's at most 6.6 units so as to stay over the
  belt; places are measured from the top of the chest. Tried on the slimmest and heaviest bodies, walking.
- **On a cape** the back symbol is on the hanging cloth, below the cape's own hood if it has one.
- **Cost**: 100 people walking, four symbols on each: a frame takes 0.7 to 1.1 ms longer (1,250 draw calls for 560), and nothing runs each frame.

## The catalog

**Before** what a policy can set was written in several places, each by hand: the order and kinds (`Archetype.ASPECTS`, `_give`), the tab's rows and their
choices (`ArchetypesWorkspace.ROWS`, `options`), and Claude's connection (`character_fields`, `set_fields`). Something new is added to
each, or it is missing from one.

**Now**: one list, `core/catalog.gd`, that is asked and never copied. Each thing that can be set is one entry:

| In an entry | Example |
|---|---|
| id, name, one line of what it is | `symbol.back`, "Symbol on the back" |
| which page it is shown on, and when it is rolled | Kit, after the clothes |
| what kind of value | a number, yes or no, a choice, a color |
| its choices, asked for each time | the symbols in this game now |
| how a person is given it | a function |

**Things advertise themselves.** The character gives its 21 entries, and there is one for each of the four symbol places. What the garments have decides what
can be used: a place none of an archetype's clothes has is grayed out, and says so. Their palettes are on the Kit page, as before. So:

- A new symbol is a choice in every policy at once.
- A shirt given a pocket place makes "Pocket symbol" usable in the policies of whoever wears it.
- The tab, limits, targets and Claude's connection all read the one list.

**What it does not do**: add a setting to policies there are already. A new thing shows as a row that is not ticked, and nobody's people
change until it is.

## Order of work

| Step | What | Difficulty | Confidence |
|---|---|---|---|
| 1, **done** | The catalog, with what there is today moved into it; the same people come out | Medium | High |
| 2, **done** | Symbols on clothes: drawn, saved, set on the Clothes and Character tabs | Medium | High |
| 3, **done** | Symbols in policies, through the catalog | Low | High |

## Symbols in policies

- **Four rows on the Kit page**, under the slots: back, pocket, left and right shoulder. Each lists the game's symbols with their pictures, and None.
- **On everything worn that has the place**, a shirt and the jacket over it alike; in each one's palette, so a region's palettes color it.
- **Rolled last**, after the kit. So a target can ask what is held; nothing can ask about a symbol. Limits count.
- **An outfit's own symbols stay** where no policy says, and None takes one off.
- **Why** says which policy it came from and what it is on, or that nothing they wear has the place.
- **Left**: long hair covers a symbol on the back, as it would.

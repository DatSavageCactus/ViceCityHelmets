// ViceCityHelmets.asi, the part of ViceCityHelmets a script can't do, by DatSavageCactus (GTA VI 1.0.2.1, ViceHook 0.28.1 or newer)
// Copyright (c) 2026 DatSavageCactus. MIT License.
//
// 1. The item wheel. Its script lists the helmet that is on, or the one noted on the vehicle the character uses. So on foot
//    with the helmet off there is nothing to list. ViceCityHelmets.luau writes the same note on the character. When that
//    one function of the wheel asks for the vehicle, and there is none with a note, this answers with the character.
//    Every other script gets the game's own answer.
// 2. The wardrobe's tiles. A tile shows the item's picture of one kind (TILE), else a colour swatch looked up by the item.
//    A swatch is only the helmet's colour: a black one is a black tile. So every helmet of ours is given the picture the
//    game already has for its style, the one it lists for the item under another kind (COLOURED). The colour lookup stays
//    for a helmet without such a picture: our items are copies the game knows no colours for, so it gets the real one's.
// 3. The wardrobe's Helmets section. VISE can add one list, not lists inside it. So once ViceCityHelmets.luau has put every
//    helmet in it, this sorts them into one list per type. Helmets becomes a page of lists like the game's own Headwear.
// 4. The check mark. The game checks what the inventory calls worn, and it never says so of our copies. For the wardrobe's
//    script only, this says it of the helmet that is on, and of the GoPro's place, or of No GoPro. It hears a pick when it is made, so the
//    check is right the first time the tiles are drawn again.
// 5. The GoPros page: a list per camera, with No GoPro and the places it can sit. The wardrobe only lists what has clothes, so there they
//    look like the helmet they are copied from. When one is picked, the game is given the helmet that is on already, or
//    nothing: so the head stays as it is. For other scripts they are the game's own kind without clothes (NO_CLOTHES). What
//    is picked goes to GoPro.luau, which puts the camera there. Which cameras there are is told by ViceCityHelmets.luau,
//    that has it from GoPro.luau: a new one needs nothing here.
// 6. Helmets that aren't bought yet. ViceCityHelmets.luau says which: for the wardrobe's script the inventory doesn't have
//    those, so the wardrobe leaves them out, and a type without any too.
// The two scripts talk to this through one of the game's own natives, asked about an item that doesn't exist (LINK).
//
// Only the item lists in the game's memory are changed, no file is loaded, and nothing of it is in a save.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
void *_ReturnAddress(void);

#define USING 0x4BF5050        // PED::GET_VEHICLE_PED_IS_USING(ped, bool), as scripts call it
#define EXIST 0x3CDA370        // DECORATOR::DECOR_EXIST_ON(entity, name)
#define SET_INT 0x3CDA220      // DECORATOR::DECOR_SET_INT(entity, name, value)
#define FROM_SCRIPT 0x3DE7511  // back in the scripts' interpreter, after a native
#define UI_DATA 0x1A87A70      // (item, out): what scripts get to know about an item's texts and pictures
#define UI_COPY 0x1A87D70      // (out, list, ., .): the last step of it, copies one item's list out
#define UI_TABLE 0xABB75A0     // what UI_DATA looks in: +0x110 rows of 0x30, by item, +0x118 how many
#define SWATCH 0x35E13B0       // (new swatch, colours of, .): a tile's swatch
#define SWATCH_OF 0x35E4200    // (colours of): the swatch's colours, or null when the game has none

static const uint8_t B_USING[] = {0x56,0x57,0x48,0x83,0xEC,0x38,0x83,0x79,0x10,0x00,0x48,0x89,0xCE};
static const uint8_t B_DECOR[] = {0x56,0x57,0x48,0x83,0xEC,0x38,0x83,0x79,0x10,0x00,0x48,0x89,0xCE};
static const uint8_t B_UI_DATA[] = {0x41,0x57,0x41,0x56,0x41,0x54,0x56,0x57,0x55,0x53,0x48,0x83,0xEC,0x50};
static const uint8_t B_UI_COPY[] = {0x41,0x56,0x56,0x57,0x53,0x48,0x83,0xEC,0x28,0x8B,0x02,0x48,0x89,0xCE};
static const uint8_t B_SWATCH[] = {0x56,0x48,0x83,0xEC,0x20,0x48,0xB8,0x00,0x00,0x00,0x80,0x07,0x00,0x00,0x00};
static const uint8_t B_SWATCH_OF[] = {0x56,0x57,0x85,0xC9,0x0F,0x84};

#define ITEM_INFO 0x3E8CF10    // ITEMDATABASE::ITEMDATABASE_FILLOUT_ITEM_INFO(item, out, .)
#define INV_ITEM 0x3E8A4B0     // INVENTORY::INVENTORY_GET_INVENTORY_ITEM(inventory, guid, out, .)
#define ALLOC 0x4D9C140        // (align, size): the game's memory, for what goes in its lists
#define FIND 0x4F66960         // (key): the game's texture of that key, or nothing
#define SETS 0xABB8E50         // the item lists

static const uint8_t B_NATIVE[] = {0x56,0x57,0x48,0x83,0xEC,0x28,0x83,0x79,0x10,0x00,0x48,0x89,0xCE,0x78,0x39,0x48,0x8D,0x3D};
static const uint8_t B_ALLOC[] = {0x48,0x89,0xC8,0x48,0x89,0xD1,0x48,0x89,0xC2,0xE9};

#define WHEEL_SCRIPT 0x17CA1D94
#define WARDROBE_SCRIPT 0x08D17348
#define NOTE_J 0x041D76C2
#define NOTE_L 0x0D0E13AA
#define TILE 0x7AFDA43C        // the kind of picture a tile shows
#define COLOURED 0xAB4B056D    // the kind helmets have

typedef struct { uint64_t *args, *ret; int32_t argc, retc; } Call;
typedef void (*Native)(Call *);
typedef struct { uint64_t key; uint32_t about[3], kind; } Picture;
typedef struct { uint32_t name, pad; void *texts; uint32_t n_texts, pad2; Picture *pictures; uint16_t n, cap; uint32_t pad3; } Ui; // 0x28

static struct { uint32_t item; const char *name; uint32_t copy; volatile LONG said, told; int hidden; } helmets[] = {
  {0x79485834, "Sport, Matte Black"},
  {0x5C471E32, "Sport, Space Gray"},
  {0x0FBC8536, "Sport, White"},
  {0xDC20DCA0, "Off-Road, Black 1"},
  {0xF6537F60, "Off-Road, Black 2"},
  {0xEA67792D, "Off-Road, Iridescent Green & Gold"},
  {0x85D33006, "Off-Road, Pearlescent White"},
  {0x0A8E76B0, "Open Face, Brown & Gold Striped"},
  {0xF76CD06D, "Open Face, Iridescent Orange"},
  {0xEF2BBFEB, "Open Face, White & Red"},
  {0x5E89C115, "Half, Black & White Striped"},
  {0x28C5D58E, "Half, Matte Black"},
  {0x0F59A2B6, "Half, Matte Green"},
  {0x247B4D11, "Final Chapter, Black Fiberglass"},
  {0xBDBCCAD3, "Skate, Black"},
  {0x5F6C8E40, "Skate, Gray Digital Camo"},
  {0x4DAEEAC5, "Skate, Matte Brown"},
  {0x17AF82E7, "Bicycle, Gray & Lime Green"},
  {0x62BD9906, "Bicycle, Iridescent Blue"},
  {0x950B7DA1, "Bicycle, White & Black"},
  {0x431EBB22, "Sport, Matte Black"},
  {0x9E66F1B5, "Sport, Space Gray"},
  {0x70B706D9, "Sport, Dark Gray"},
  {0x91305748, "Sport, White"},
  {0x588C7D01, "Off-Road, Fluoro Green & Black"},
  {0x46F4D9D2, "Off-Road, Iridescent Green & Gold"},
  {0xE24D9085, "Off-Road, White & Black"},
  {0xEEB60A7A, "Open Face, Brown & Gold Striped"},
  {0x1D08671E, "Open Face, Iridescent Orange"},
  {0x80BC2E88, "Open Face, White & Red"},
  {0xCA016058, "Half, Black & White Striped"},
  {0xA1730F3C, "Half, Matte Black"},
  {0xBCD8C607, "Half, Matte Green"},
  {0xC3A45326, "Final Chapter, Black Fiberglass"},
  {0xA2CEE74C, "Skate, Black"},
  {0xCC2F3A0C, "Skate, Leopard Print"},
  {0x855DAC36, "Skate, Gloss White"},
  {0x14CFC80D, "Bicycle, Gray & Lime Green"},
  {0x385F0F2B, "Bicycle, Iridescent Blue"},
  {0x0B8EB58B, "Bicycle, White & Black"},
};
#define HELMETS (sizeof helmets / sizeof *helmets)
// Our own tile pictures. They come with the mod (mods/textures/vicecityhelmets_*.dgtex) and VISE's vise-textures.asi puts
// them in the game's data/ttdb/ui/ttdb_ui.ttpf. The keys are the ones in those files.
static struct { uint32_t item; uint64_t key; volatile LONG told; } own[] = {
  {0x79485834, 0xFFFEB48FC98B2183}, {0x5C471E32, 0xFFFED34494721BF0}, {0x0FBC8536, 0xFFFF1565189A7F60}, // Jason: Matte Black, Space Gray, White
  {0x431EBB22, 0xFFFEB48FC98B2183}, {0x9E66F1B5, 0xFFFED34494721BF0}, {0x70B706D9, 0xFFFE6CB5465FDF52}, {0x91305748, 0xFFFF1565189A7F60}, // Lucia: + Dark Gray
  {0xDC20DCA0, 0xFFFF58C5CFECD6EF}, {0xF6537F60, 0xFFFF9DD6CE2AEE04}, {0xEA67792D, 0xFFFF6DD6017DCAD2}, {0x85D33006, 0xFFFE638C7F9DD181}, {0x588C7D01, 0xFFFFC153F45D1669}, {0x46F4D9D2, 0xFFFF6DD6017DCAD2}, {0xE24D9085, 0xFFFFCB576C7B9FBD}, // Off-Road
  {0x0A8E76B0, 0xFFFE5DDA22947EB9}, {0xF76CD06D, 0xFFFF2C5E59C1B01C}, {0xEF2BBFEB, 0xFFFEA2F80299E7EF}, {0xEEB60A7A, 0xFFFE5DDA22947EB9}, {0x1D08671E, 0xFFFF2C5E59C1B01C}, {0x80BC2E88, 0xFFFEA2F80299E7EF}, // Open Face
  {0x5E89C115, 0xFFFF07818F8FEE62}, {0x28C5D58E, 0xFFFF848DD5405CE1}, {0x0F59A2B6, 0xFFFFC10A51A2CF53}, {0xCA016058, 0xFFFF07818F8FEE62}, {0xA1730F3C, 0xFFFF848DD5405CE1}, {0xBCD8C607, 0xFFFFC10A51A2CF53}, // Half
  {0xBDBCCAD3, 0xFFFEE568C48D32DE}, {0x5F6C8E40, 0xFFFFA1AB3796F6E4}, {0x4DAEEAC5, 0xFFFE92DCCD9ECAE0}, {0xA2CEE74C, 0xFFFEE568C48D32DE}, {0xCC2F3A0C, 0xFFFF259C7346C1F8}, {0x855DAC36, 0xFFFE723C9B518F2F}, // Skate
  {0x17AF82E7, 0xFFFFB92B39C70D75}, {0x62BD9906, 0xFFFFA4B4DD80F32A}, {0x950B7DA1, 0xFFFEAC96BB189777}, {0x14CFC80D, 0xFFFFB92B39C70D75}, {0x385F0F2B, 0xFFFFA4B4DD80F32A}, {0x0B8EB58B, 0xFFFEAC96BB189777}, // Bicycle
};
#define OWN (sizeof own / sizeof *own)
static int can_find;
#define CAMERAS 8
#define SPOTS 4 // No GoPro, Top, Left side, Right side
#define EACH (SPOTS * 2) // Jason's, then Lucia's
static struct { uint32_t key, items[EACH]; } cameras[CAMERAS]; // key: of its list
static int n_cameras;
#define OURS (HELMETS + CAMERAS * EACH)
#define CAMERA(i) (((i) - (int)HELMETS) / EACH)
#define SPOT(i) (((i) - (int)HELMETS) % SPOTS ? CAMERA(i) * 3 + ((i) - (int)HELMETS) % SPOTS : 0) // where a GoPro is, as the scripts say it: 0 nowhere, 1 to 3 the first camera, 4 to 6 the next
static uint8_t may[256]; // by an item's last byte: whether it can be one of ours

// One of ours: 0 to HELMETS - 1 a helmet, from there a GoPro. -1: not ours.
static int ours(uint32_t item) {
  if (!may[(uint8_t)item]) return -1;
  for (size_t i = 0; i < HELMETS; i++) if (helmets[i].copy == item) return (int)i;
  for (int c = 0; c < n_cameras; c++) for (int i = 0; i < EACH; i++) if (cameras[c].items[i] == item) return (int)HELMETS + c * EACH + i;
  return -1;
}
static uint32_t item_of(int i) { return i < (int)HELMETS ? helmets[i].copy : cameras[CAMERA(i)].items[(i - (int)HELMETS) % EACH]; }

static HMODULE self;
static uint8_t *game;
static HANDLE file = INVALID_HANDLE_VALUE;
static BOOL (*mem_read)(const void *, void *, size_t);
static BOOL (*hook_remove)(int);
static int hooks[6], hooked;
static Native o_using, o_info, o_inv;
static void *(*o_swatch)(void *, uint32_t, uint32_t);
static void (*o_ui_data)(uint32_t, void *, void *, void *), (*o_ui_copy)(void *, const Ui *, void *, void *);

static void line(const char *text, int n) {
  char l[256]; SYSTEMTIME t; DWORD done;
  if (file == INVALID_HANDLE_VALUE) return;
  GetLocalTime(&t);
  n = snprintf(l, sizeof l, "%02d:%02d:%02d %.*s\r\n", t.wHour, t.wMinute, t.wSecond, n < 200 ? n : 200, text);
  WriteFile(file, l, (DWORD)n, &done, NULL);
}
#define SAY(...) do { char s_[200]; int n_ = snprintf(s_, sizeof s_, __VA_ARGS__); line(s_, n_); } while (0)

static uint32_t joaat(const char *s) {
  uint32_t h = 0;
  for (; *s; s++) { h += (uint8_t)*s; h += h << 10; h ^= h >> 6; }
  h += h << 3; h ^= h >> 11; return h + (h << 15);
}

// 1. The wheel -------------------------------------------------------------------------------------------------------------

enum { NOBODY, LISTING, PICKING };
#define AT(p, off) (*(uint64_t *)((uint8_t *)(p) + (off)))

// Where in this script the call comes from, 0 when another one is calling. The interpreter keeps the script and its thread
// beside the call.
static uint32_t place_in(uint32_t script, const Call *c, int direct) {
  uint64_t program, code, at;
  uint32_t hash;
  if (direct) {
    program = AT(c, -0x58);
    if (*(uint32_t *)(program + 0x10) != script) return 0;
    code = AT(program, 0xE8);
    at = AT(AT(AT(c, -0x50), 0x48), 0);
  } else { // something sits in between (a native tracer), or it is no script of the game's: nothing is sure then
    uint64_t thread, frame;
    if (!mem_read((uint8_t *)c - 0x58, &program, 8) || !mem_read((void *)(program + 0x10), &hash, 4) || hash != script ||
        !mem_read((void *)(program + 0xE8), &code, 8) || !mem_read((uint8_t *)c - 0x50, &thread, 8) ||
        !mem_read((void *)(thread + 0x48), &frame, 8) || !mem_read((void *)frame, &at, 8)) return 0;
  }
  at -= code;
  return at < 0x10000000 ? (uint32_t)at : 0;
}
// The functions of that script this call came through, the innermost first: the interpreter has them one below the other.
#define FRAME 0x38 // of each: where it goes on, and its script
#define DEEP 24
typedef struct { uint32_t at[DEEP]; int n; } Way;
static void way_of(uint32_t script, const Call *c, int direct, Way *w) {
  uint64_t thread, top, f[2], code;
  uint32_t hash;
  w->n = 0;
  if (!(w->at[0] = place_in(script, c, direct))) return;
  w->n = 1;
  if (!mem_read((uint8_t *)c - 0x50, &thread, 8) || !mem_read((void *)(thread + 0x48), &top, 8)) return;
  while (w->n < DEEP && mem_read((void *)(top -= FRAME), f, sizeof f) && f[0] && f[1] &&
         mem_read((void *)(f[1] + 0x10), &hash, 4) && mem_read((void *)(f[1] + 0xE8), &code, 8)) {
    uint64_t at = f[0] - code;
    if (at >= 0x10000000) return; // below the first one
    w->at[w->n++] = hash == script ? (uint32_t)at : 0;
  }
}
static int through(const Way *w, uint32_t from, uint32_t to) {
  for (int i = 0; i < w->n; i++) if (w->at[i] >= from && w->at[i] < to) return i;
  return -1;
}
static int asking(const Call *c, int direct) {
  uint32_t at = place_in(WHEEL_SCRIPT, c, direct);
  return at > 0x6F74A && at < 0x6FC02 ? LISTING : at > 0x12742 && at < 0x127F6 ? PICKING : NOBODY;
}

static int noted(const uint64_t who[2], uint32_t note) {
  uint64_t a[4] = {who[0], who[1], note, 0}, r[2] = {0, 0};
  Call c = {a, r, 3, 1};
  if (!who[0]) return 0;
  ((Native)(game + EXIST))(&c);
  return (uint8_t)r[0] != 0;
}

static volatile LONG listed, picked;

static void h_using(Call *c) {
  int direct = (uint8_t *)_ReturnAddress() == game + FROM_SCRIPT, who;
  if (c->argc < 2 || !c->ret || (who = asking(c, direct)) == NOBODY) { o_using(c); return; }
  uint64_t ped[2] = {c->args[0], c->args[1]};
  o_using(c);
  uint32_t note = noted(ped, NOTE_J) ? NOTE_J : noted(ped, NOTE_L) ? NOTE_L : 0;
  if (!note) return; // no helmet picked: the game's own way
  if (who == PICKING) { // the other one's note tells the script that the wheel was used
    uint64_t a[4] = {ped[0], ped[1], note ^ NOTE_J ^ NOTE_L, 1}, r[2] = {0, 0};
    Call set = {a, r, 4, 1};
    ((Native)(game + SET_INT))(&set);
    if (InterlockedIncrement(&picked) <= 20) SAY("wheel: the helmet in Headgear was picked");
  }
  uint64_t veh[2] = {c->ret[0], c->ret[1]};
  if (veh[0] && (who == PICKING || noted(veh, note))) return;
  c->ret[0] = ped[0]; c->ret[1] = ped[1];
  if (who == LISTING && InterlockedIncrement(&listed) <= 3) SAY("wheel: Headgear asked%s, answered with the noted helmet", veh[0] ? " in a vehicle without one" : " on foot");
}

// 2. The tiles -------------------------------------------------------------------------------------------------------------

static volatile LONG others;

static void *h_swatch(void *mem, uint32_t of, uint32_t second) {
  for (size_t i = 0; i < HELMETS; i++) if (of == helmets[i].copy) {
    void *has = ((void *(*)(uint32_t))(game + SWATCH_OF))(of = helmets[i].item);
    if (!InterlockedExchange(&helmets[i].said, 1)) SAY("tile: %s: %s", helmets[i].name, has ? "the game has its colours" : "the game has NO colours for it, stays grey");
    return o_swatch(mem, of, second);
  }
  if (others < 40 && InterlockedIncrement(&others) <= 40)
    SAY("tile: another item %08X (%08X): %s", (unsigned)of, (unsigned)second, ((void *(*)(uint32_t))(game + SWATCH_OF))(of) ? "has colours" : "no colours");
  return o_swatch(mem, of, second);
}

static DWORD asks = TLS_OUT_OF_INDEXES; // which of our helmets this thread is asking about just now, 1 = the first
static volatile LONG seen;

static void h_ui_data(uint32_t item, void *out, void *c, void *d) {
  int i = ours(item);
  if (i < 0) { o_ui_data(item, out, c, d); return; }
  TlsSetValue(asks, (void *)(size_t)(i + 1));
  o_ui_data(item, out, c, d);
  TlsSetValue(asks, NULL);
}

// The picture of the game's own camera, for the GoPros.
static const Picture *camera(void) {
  static const char *const names[] = {"weaponspec_tool_camera_default", "weapon_tool_camera"};
  const uint8_t *all = (const uint8_t *)AT(game + UI_TABLE, 0);
  if (!all) return NULL;
  const uint8_t *rows = (const uint8_t *)AT(all, 0x110);
  int n = *(const uint16_t *)(all + 0x118);
  for (int k = 0; k < 2 && rows; k++) {
    uint32_t item = joaat(names[k]);
    int low = 0, high = n;
    while (low < high) { int mid = (low + high) / 2; if (*(const uint32_t *)(rows + mid * 0x30) < item) low = mid + 1; else high = mid; }
    if (low == n || *(const uint32_t *)(rows + low * 0x30) != item) continue;
    const Ui *ui = (const Ui *)(rows + low * 0x30 + 8);
    const Picture *best = NULL;
    for (int i = 0; i < ui->n && i < 16; i++)
      if (ui->pictures[i].key && (!best || ui->pictures[i].kind == TILE || (ui->pictures[i].kind == COLOURED && best->kind != TILE))) best = &ui->pictures[i];
    if (best) return best;
  }
  return NULL;
}

// VODKA rewrites how it reaches the thread's data, so both forms are right.
static int is_find(const uint8_t *c) {
  static const uint8_t load[] = {0x65,0x48,0x8B,0x04,0x25,0x58,0x00,0x00,0x00}, nop[] = {0x0F,0x1F,0x40,0x00};
  return !memcmp(c, "\x56\x48\x83\xEC\x20", 5) && !memcmp(c + 14, "\x48\x89\xCE\x48\x8B\x00\x83\xB8\x20", 9) &&
         (!memcmp(c + 5, load, sizeof load) || (c[5] == 0xE8 && !memcmp(c + 10, nop, sizeof nop)));
}

// Our own picture of a helmet. Only when the game has it: otherwise the helmet keeps the game's.
static uint64_t own_picture(size_t helmet) {
  for (size_t i = 0; i < OWN; i++) if (own[i].item == helmets[helmet].item) {
    int there = can_find && ((const void *(*)(uint64_t))(game + FIND))(own[i].key) != NULL;
    if (InterlockedExchange(&own[i].told, there + 1) != there + 1)
      SAY("tile: %s: our own picture %s", helmets[helmet].name, there ? "is in the game" : can_find ? "is NOT in the game, the game's own is used" : "can't be looked up, the game's own is used");
    return there ? own[i].key : 0;
  }
  return 0;
}

static void h_ui_copy(void *out, const Ui *ui, void *c, void *d) {
  size_t which = (size_t)TlsGetValue(asks);
  if (which > HELMETS) {
    static volatile LONG told;
    const Picture *cam = camera();
    if (!InterlockedExchange(&told, 1)) {
      if (cam) SAY("tile: the GoPros: the game's camera picture %08X%08X, kind %08X", (unsigned)(cam->key >> 32), (unsigned)cam->key, (unsigned)cam->kind);
      else SAY("tile: the GoPros: no camera picture found, they stay without");
    }
    if (cam) { // only this one: the rest is the helmet's they were copied from
      Picture list[2] = {*cam, *cam};
      Ui mine = *ui;
      list[0].kind = TILE; list[1].kind = COLOURED;
      mine.pictures = list; mine.n = mine.cap = 2;
      o_ui_copy(out, &mine, c, d);
      return;
    }
  } else if (ui->n && ui->n < 8 && which) {
    Picture list[8];
    Ui mine = *ui;
    int from = -1;
    memcpy(list, ui->pictures, ui->n * sizeof *list);
    for (int i = 0; i < ui->n; i++) {
      if (list[i].kind == TILE) from = -2;
      if (list[i].kind == COLOURED && from == -1) from = i;
    }
    if (from >= 0) {
      list[mine.n] = list[from];
      uint64_t key = own_picture(which - 1);
      if (key) list[mine.n].key = key;
      list[mine.n++].kind = TILE;
      mine.pictures = list;
      if (!InterlockedExchange(&helmets[which - 1].told, 1)) SAY("tile: %s: told of its picture %08X%08X", helmets[which - 1].name, (unsigned)(list[mine.n - 1].key >> 32), (unsigned)list[mine.n - 1].key);
      o_ui_copy(out, &mine, c, d);
      return;
    }
    if (from == -1 && !InterlockedExchange(&helmets[which - 1].told, 1)) SAY("tile: %s: the game has no picture for it", helmets[which - 1].name);
  } else if (seen < 20 && ui->n && ui->n < 64) for (int i = 0; i < ui->n; i++) // which of the game's own items have one
    if (ui->pictures[i].kind == TILE && InterlockedIncrement(&seen) <= 20)
      SAY("tile: the game's own %08X has a tile picture %08X%08X", (unsigned)ui->name, (unsigned)(ui->pictures[i].key >> 32), (unsigned)ui->pictures[i].key);
  o_ui_copy(out, ui, c, d);
}

// 3. A list per type -------------------------------------------------------------------------------------------------------

// The lists' keys, which are also their titles' (ViceCityHelmets.luau sets the words). A helmet's type is how its name starts.
static struct { const char *name, *starts; uint32_t key; } types[] = {
  {"vicecityhelmets_sport", "Sport"}, {"vicecityhelmets_offroad", "Off-Road"}, {"vicecityhelmets_open", "Open Face"},
  {"vicecityhelmets_half", "Half"}, {"vicecityhelmets_final", "Final Chapter"}, {"vicecityhelmets_skate", "Skate"},
  {"vicecityhelmets_bicycle", "Bicycle"}, {"vicecityhelmets_gopros", NULL},
};
#define TYPES 8
#define SECTION 0x8327DF51     // joaat("ViceCityHelmets"), the script's Helmets section

typedef struct { uint32_t item, tag, rest[4]; } Entry; // 0x18
typedef struct Node {
  uint32_t key, look; uint64_t flags; uint8_t more[8]; // look: how it is shown, as a page of lists or as a list of items
  struct Node **kids; uint16_t n_kids, cap_kids; uint32_t pad;
  Entry *items; uint16_t n, cap; uint32_t pad2;
} Node; // 0x38
typedef struct { uint32_t name, pad; Node **roots; uint16_t n, cap; uint8_t rest[0x14]; } Set; // 0x28

static int can_sort;
static int in_lists; // helmets and GoPros in the lists at the last sorting
static int gopros_in, page_ok; // page_ok: the wardrobe lists what was made

static int sane(const void *p) { return (uint64_t)p > 0x10000 && (uint64_t)p < 0x7FFFFFFF0000 && !((uint64_t)p & 7); }
static void *fresh(size_t size) {
  void *p = ((void *(*)(uint64_t, uint64_t))(game + ALLOC))(16, size);
  if (p) memset(p, 0, size);
  return p;
}
static int type_of(int i) {
  if (i >= (int)HELMETS) return TYPES - 1;
  for (int t = 0; t < TYPES - 1; t++) if (!strncmp(helmets[i].name, types[t].starts, strlen(types[t].starts))) return t;
  return -1;
}
// The list one of ours belongs in.
static uint32_t home(int i) { int t = type_of(i); return i >= (int)HELMETS ? cameras[CAMERA(i)].key : t < 0 ? 0 : types[t].key; }

// The wardrobe's script shows a list with one of these looks, or this flag, as a tab at the top (func_ff432), and leaves it
// out of the rows of a page (func_6d0ba2). Accessories itself is one.
static int is_tab(const Node *n) { return n->look == 0xBAEE5C24 || n->look == 0x70734FA0 || (n->flags & 4); }
static int is_row(const Node *n) { return !is_tab(n) && !n->more[0]; }

typedef struct { Entry have[OURS * 2]; int n, wrong; const Node *like; } Found; // room for one that comes twice
// All of ours in this node and in the lists inside it. 0: something else is in there.
static int gather(const Node *node, int depth, Found *f) {
  if (!sane(node) || depth > 3 || node->n_kids > TYPES + CAMERAS || (node->n_kids && !sane(node->kids)) || (node->n && !sane(node->items))) return 0;
  if (node->n && !f->like) f->like = node;
  if (node->n && node->n_kids) f->wrong = 1;
  for (int i = 0; i < node->n; i++) {
    int which = ours(node->items[i].item), twice = 0;
    if (which < 0 || !home(which)) return 0;
    for (int j = 0; j < f->n; j++) twice |= f->have[j].item == node->items[i].item;
    if (twice) { f->wrong = 1; continue; }
    if (f->n == OURS * 2) return 0;
    if (node->key != home(which)) f->wrong = 1;
    f->have[f->n++] = node->items[i];
  }
  for (int i = 0; i < node->n_kids; i++) if (!gather(node->kids[i], depth + 1, f)) return 0;
  return 1;
}
// Shown the same way. The flags' upper half is another name, of which it isn't known what it does: that stays ours.
static void as(Node *n, const Node *look) { n->look = look->look; n->flags = (n->flags & ~0xFFFFFFFFull) | (uint32_t)look->flags; memcpy(n->more, look->more, sizeof n->more); }

// One of the game's own pages of lists in there, such as Headwear: a row that has lists inside.
static const Node *example(const Node *page) {
  for (int i = 0; i < page->n_kids && i < 1000; i++) {
    const Node *a = page->kids[i];
    if (!sane(a) || a->key == SECTION || !is_row(a) || !a->n_kids || a->n_kids > 1000 || !sane(a->kids)) continue;
    for (int j = 0; j < a->n_kids; j++) if (sane(a->kids[j]) && is_row(a->kids[j])) return a;
  }
  return NULL;
}
static void tell(const char *what, const Node *n) {
  SAY("lists: %s %08X: look %08X, flags %08X %08X, more %02X, %d lists, %d items%s", what, (unsigned)n->key, (unsigned)n->look, (unsigned)n->flags, (unsigned)(n->flags >> 32), n->more[0],
      n->n_kids, n->n, is_row(n) ? "" : ", not a row");
}

// Sorts one Helmets section, found in page. 1: done, 0: it was in order already, -1: left as it is.
static int sort_section(const Node *page, Node *all) {
  Found f = {.n = 0};
  if (!gather(all, 0, &f) || !f.like) return -1;
  int lists_n = 0, count[TYPES] = {0}, per[CAMERAS] = {0};
  for (int i = 0; i < f.n; i++) {
    int which = ours(f.have[i].item), t = type_of(which);
    if (!count[t]++) lists_n++;
    if (which >= (int)HELMETS && !per[CAMERA(which)]++) lists_n++;
  }
  in_lists = f.n; gopros_in = count[TYPES - 1];
  if (!f.wrong && is_row(all)) return 0;
  const Node *outer = example(page);
  static int told;
  if (!told) {
    told = 1;
    tell("the page", page); tell("ours", all);
    for (int i = 0; i < page->n_kids && i < 12; i++) if (sane(page->kids[i])) tell(" in it", page->kids[i]);
    if (outer) for (int i = 0; i < outer->n_kids && i < 6; i++) if (sane(outer->kids[i])) tell("  in the example", outer->kids[i]);
    if (!outer) SAY("lists: the game has no page of lists there, ours keep the look they have");
  }
  Node **kids = fresh((TYPES + CAMERAS) * sizeof *kids), *lists = fresh((size_t)lists_n * sizeof *lists);
  Entry *items = fresh((size_t)f.n * sizeof *items);
  if (!kids || !lists || !items) return -1;
  Node plain = *f.like; // a list of items, as the script made it: the game showed that one
  plain.kids = NULL; plain.n_kids = plain.cap_kids = 0; plain.n = plain.cap = 0;
  Node **camera_kids = kids + TYPES;
  int made = 0;
  for (int t = 0; t < TYPES; t++) if (count[t]) {
    Node *list = lists++;
    *list = plain;
    list->key = types[t].key;
    kids[made++] = list;
    for (int c = t == TYPES - 1 ? 0 : -1; c < (t == TYPES - 1 ? n_cameras : 0); c++) { // the helmets of this type, or each camera's places
      Node *leaf = list;
      if (c >= 0) {
        if (!per[c]) continue;
        leaf = lists++;
        *leaf = plain;
        leaf->key = cameras[c].key;
        camera_kids[list->n_kids++] = leaf;
        list->kids = camera_kids; list->cap_kids = CAMERAS;
      }
      leaf->items = items;
      // the order of the names above, whichever came in first
      for (int i = 0; i < (int)HELMETS + n_cameras * EACH; i++) if (home(i) == leaf->key)
        for (int j = 0; j < f.n; j++) if (f.have[j].item == item_of(i)) { *items++ = f.have[j]; leaf->n++; }
      leaf->cap = leaf->n;
    }
    if (list->n_kids) { list->items = NULL; if (outer) as(list, outer); }
  }
  as(all, &plain); // the last build made it a tab
  if (outer) as(all, outer);
  all->kids = kids; all->cap_kids = TYPES; all->n_kids = (uint16_t)made;
  all->n = 0;
  tell("made", all);
  return 1;
}

static int sorted, refused;
static void look_in(Node *node, int depth, int *left) {
  if (!sane(node) || depth > 8 || --*left < 0 || node->n_kids > 1000 || (node->n_kids && !sane(node->kids))) return;
  for (int i = 0; i < node->n_kids; i++) {
    Node *kid = node->kids[i];
    if (sane(kid) && kid->key == SECTION) { int r = sort_section(node, kid); sorted += r > 0; refused += r < 0; page_ok &= r >= 0 && is_row(kid); }
    else look_in(kid, depth + 1, left);
  }
}
static void sort_all(void) {
  uint8_t *db = (uint8_t *)AT(game + SETS, 0);
  sorted = refused = 0; gopros_in = 0; page_ok = 1;
  if (!can_sort || !sane(db)) return;
  Set *sets = (Set *)AT(db, 0x10);
  int n = *(uint16_t *)(db + 0x18), left = 65536;
  if (!n || !sane(sets)) return;
  for (int i = 0; i < n; i++) if (sets[i].n && sets[i].n < 1000 && sane(sets[i].roots))
    for (int j = 0; j < sets[i].n; j++) look_in(sets[i].roots[j], 1, &left);
  if (sorted || refused) SAY("types: %d Helmets section(s) sorted, %d left alone, %d items, %d of them GoPros", sorted, refused, in_lists, gopros_in);
}

// 4 and 5. The check mark and the GoPros -----------------------------------------------------------------------------------

#define NO_CLOTHES 0x9D0E96C2  // the kind of the game's own wardrobe items that put nothing on
#define LINK 0x77DB8413        // the item that doesn't exist: ViceCityHelmets.luau and GoPro.luau ask about it
#define GUESS 5000             // ms a pick in the wardrobe counts before it is seen on the head

// All of this happens on the scripts' thread.
static uint32_t worn;          // our copy of the helmet that is on, 0 without one
static ULONGLONG worn_at;      // when the script last said so
static uint32_t guess;         // what was picked just now: the game shows the check before the script can see the helmet
static ULONGLONG guess_from, guess_to;
static uint32_t picks, pick, pick_off; // helmets picked in the wardrobe, the last one, whether it was to take it off
static uint32_t place, presses;        // where the GoPro is (0 nowhere, else see SPOT), and how often that was picked
static ULONGLONG gopro_at;             // when GoPro.luau last asked
static ULONGLONG looked_at;            // when the wardrobe last looked whether there is a GoPro to list
static int drawn;                      // it has shown one


// The wardrobe's script, function by function: from, and where the next one starts.
#define PRESS 0x982B1E, 0x98413D    // a press on a tile: asks whether it is worn (WORN), then puts it on (PUT_ON) or takes it off
#define PUT_ON 0x9827EF, 0x982B1E
#define EQUIP 0x768241, 0x768C33    // PUT_ON's last step, where the item's clothes go on
#define WORN 0x605A5B, 0x605BBF
#define TILES 0x6804D8, 0x6812E5
#define STORE_PRESS 0x910C7F, 0x911A2B // the same in a clothing store's menu
static struct { uint32_t item; int open, on; ULONGLONG done; } press; // open: heard that it is pressed, not yet what comes of it

static uint32_t head(void) { ULONGLONG now = GetTickCount64(); return now < guess_to ? guess : worn; }

static int is_on(int i) { return i >= (int)HELMETS ? place == (uint32_t)SPOT(i) : helmets[i].copy == head(); }

static void used(int i, int on) {
  if (i >= (int)HELMETS) {
    uint32_t to = (uint32_t)SPOT(i);
    place = place == to ? 0 : to; // the checked place again takes it off too; No GoPro is always off
    if (++presses <= 40) SAY("wardrobe: GoPro %d picked: %s", CAMERA(i) + 1, !place ? "off" : place % 3 == 1 ? "top" : place % 3 == 2 ? "left side" : "right side");
    return;
  }
  pick_off = (uint32_t)on;
  pick = helmets[i].copy;
  guess = on ? 0 : pick;
  guess_from = GetTickCount64();
  guess_to = guess_from + GUESS;
  if (++picks <= 40) SAY("wardrobe: %s picked, to %s", helmets[i].name, on ? "take it off" : "put it on");
}
// The press is over and nothing was put on. With the worn helmet that means it comes off.
static void settle(void) {
  int i = press.open ? ours(press.item) : -1;
  press.open = 0;
  if (i >= 0 && i < (int)HELMETS && press.on) used(i, 1);
}

// What the scripts say and hear. who 1: ViceCityHelmets.luau, 2: GoPro.luau, 3: ViceCityHelmets.luau wants the types sorted.
// 4: it tells of a camera, b[0] which, b[1] its list, b[2] on its items. 5: whether a helmet (b[0], our copy) is left out of
// the wardrobe (b[1]).
static int link(uint32_t *b, uint32_t who) {
  ULONGLONG now = GetTickCount64();
  if (who == 1) {
    settle();
    worn = b[0]; worn_at = now;
    if (now < guess_to && worn == guess && now > guess_from + 400) guess_to = 0; // not sooner: it may be from before the pick
    b[2] = picks; b[3] = pick; b[4] = pick_off; b[5] = 12;
    b[6] = gopro_at && now - gopro_at < 3000;
  } else if (who == 2) {
    if (b[0] == presses) place = b[1] <= CAMERAS * 3 ? b[1] : 0; // it knows of every press, so it is right
    gopro_at = now;
    b[2] = presses; b[3] = place; b[4] = gopros_in > 0 && page_ok;
    b[5] = (uint32_t)drawn; b[6] = looked_at && now - looked_at > 10000;
  } else if (who == 3) {
    sort_all();
    b[2] = (uint32_t)sorted; b[3] = (uint32_t)refused; b[4] = (uint32_t)in_lists; b[5] = (uint32_t)gopros_in; b[6] = (uint32_t)can_sort;
  } else if (who == 4) {
    uint32_t c = b[0];
    if (c > (uint32_t)n_cameras || c >= CAMERAS || !b[1]) return 0; // one after the other
    cameras[c].key = b[1];
    for (int i = 0; i < EACH; i++) may[(uint8_t)(cameras[c].items[i] = b[2 + i])] = 1;
    if (c == (uint32_t)n_cameras) n_cameras++;
  } else if (who == 5) {
    int i = ours(b[0]);
    if (i < 0 || i >= (int)HELMETS) return 0;
    helmets[i].hidden = b[1] != 0;
  } else return 0;
  return 1;
}

static int saw; // presses written out in full
static void say_way(const char *what, int i, const Way *w) {
  char t[200]; int n = 0;
  for (int k = 0; k < w->n && n < 150; k++) n += snprintf(t + n, sizeof t - n, " %X", (unsigned)w->at[k]);
  SAY("%s %08X, through%s", what, (unsigned)item_of(i), t);
}

static void h_info(Call *c) {
  int direct = (uint8_t *)_ReturnAddress() == game + FROM_SCRIPT, i;
  uint32_t item = (uint32_t)c->args[0];
  uint8_t *out = (uint8_t *)c->args[1]; // before the call: the answer may go where the questions were
  if (item == LINK && out && c->ret && c->argc >= 3) { c->ret[0] = (uint64_t)link((uint32_t *)out, (uint32_t)c->args[2]); return; }
  uint64_t third = c->argc >= 3 ? c->args[2] : 0;
  o_info(c);
  if ((i = ours(item)) < 0 || !out || !c->ret || !(uint8_t)c->ret[0]) return;
  Way w;
  way_of(WARDROBE_SCRIPT, c, direct, &w);
  if (!w.n) { // another script
    if (i >= (int)HELMETS) { memcpy(out + 4, &(uint32_t){NO_CLOTHES}, 4); memset(out + 0x18, 0, 4); }
    return;
  }
  ULONGLONG now = GetTickCount64();
  int menu = through(&w, PRESS) >= 0 || through(&w, STORE_PRESS) >= 0, equip = through(&w, EQUIP) >= 0;
  if (equip && (!press.done || now - press.done > 150 || press.open)) { // once per press: it asks more than once
    if (saw < 5) { saw++; say_way("wardrobe: put on", i, &w); }
    if (menu) { int on = press.open && press.item == item && press.on; press.open = 0; press.done = now; used(i, on); }
  }
  if (!menu) settle();
  if (i < (int)HELMETS) return;
  if (equip || through(&w, PUT_ON) >= 0 || through(&w, STORE_PRESS) >= 0) {
    uint32_t kit = 0, now_on = head();
    if (now_on) {
      uint32_t of[0x20] = {0};
      uint64_t a[4] = {now_on, (uint64_t)of, third, 0}, r[2] = {0, 0};
      Call ask = {a, r, 3, 1};
      o_info(&ask);
      if ((uint8_t)r[0]) kit = of[6];
    }
    memcpy(out + 0x18, &kit, 4);
  } else if (through(&w, TILES) >= 0) { if (!drawn) SAY("wardrobe: the GoPros are shown"); drawn = 1; }
  else looked_at = now;
}

static void h_inv(Call *c) {
  int direct = (uint8_t *)_ReturnAddress() == game + FROM_SCRIPT, i;
  uint8_t *out = c->argc >= 3 ? (uint8_t *)c->args[2] : NULL;
  o_inv(c);
  if (!out || !c->ret || !(uint8_t)c->ret[0] || (i = ours(*(uint32_t *)(out + 0x10))) < 0) return;
  Way w;
  way_of(WARDROBE_SCRIPT, c, direct, &w);
  if (!w.n) return;
  if (i < (int)HELMETS && helmets[i].hidden) { c->ret[0] = 0; return; }
  if (i < (int)HELMETS && (!worn_at || GetTickCount64() - worn_at > 5000)) return; // the script is gone: nobody knows
  int menu = through(&w, PRESS), k = through(&w, WORN);
  if (menu < 0) menu = through(&w, STORE_PRESS);
  if (menu < 0) settle();
  else if (k >= 0 && menu == k + 1) { // the press itself asks, before anything else
    settle();
    press.item = item_of(i); press.on = is_on(i); press.open = 1;
  }
  // While a GoPro is being picked it counts as not worn, on or off: the way that puts on, and draws the tiles again.
  out[0x28] = (uint8_t)(i >= (int)HELMETS && menu >= 0 ? 0 : is_on(i));
}

// --------------------------------------------------------------------------------------------------------------------------

__declspec(dllexport) void ViceHookOnLoad(void) {
  if (hooked) return;
  HMODULE v = GetModuleHandleA("ViceHook.dll"); if (!v) return;
  void (*say)(const char *) = (void *)GetProcAddress(v, "logLine"); if (!say) return;
  uint8_t *(*base)(void) = (void *)GetProcAddress(v, "getGameBase");
  int (*install)(HMODULE, void *, void *, void **, const void *, int) = (void *)GetProcAddress(v, "hookInstall");
  hook_remove = (void *)GetProcAddress(v, "hookRemove");
  mem_read = (void *)GetProcAddress(v, "memRead");
  if (!base || !install || !hook_remove || !mem_read) { say("ViceCityHelmets: needs ViceHook 0.28.1 or newer, off"); return; }
  game = base(); if (!game) return;
  hooked = 1;
  char f[MAX_PATH + 40]; DWORD n = GetModuleFileNameA(self, f, MAX_PATH); char *d = n && n < MAX_PATH ? strrchr(f, '\\') : NULL;
  if (d) { strcpy(d + 1, "ViceCityHelmets.log"); file = CreateFileA(f, GENERIC_WRITE, FILE_SHARE_READ, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL); }
  for (size_t i = 0; i < HELMETS; i++) {
    char name[32]; snprintf(name, sizeof name, "vicecityhelmets2_%08x", (unsigned)helmets[i].item);
    may[(uint8_t)(helmets[i].copy = joaat(name))] = 1;
  }
  for (int i = 0; i < EACH; i++) { // the first camera, which can be in a save already
    static const char *const names[] = {"off", "top", "left", "right"};
    char name[40]; snprintf(name, sizeof name, "vicecityhelmets2_gopro_%s_%c", names[i % SPOTS], i < SPOTS ? 'j' : 'l');
    may[(uint8_t)(cameras[0].items[i] = joaat(name))] = 1;
  }
  cameras[0].key = joaat("vicecityhelmets_gopro_hero");
  n_cameras = 1;
  for (int i = 0; i < TYPES; i++) types[i].key = joaat(types[i].name);
  uint8_t b[32];
  int wheel = mem_read(game + EXIST, b, sizeof B_DECOR) && !memcmp(b, B_DECOR, sizeof B_DECOR) &&
              mem_read(game + SET_INT, b, sizeof B_DECOR) && !memcmp(b, B_DECOR, sizeof B_DECOR);
  int tiles = mem_read(game + SWATCH_OF, b, sizeof B_SWATCH_OF) && !memcmp(b, B_SWATCH_OF, sizeof B_SWATCH_OF);
  if (wheel) hooks[0] = install(self, game + USING, h_using, (void **)&o_using, B_USING, sizeof B_USING);
  if (tiles) hooks[1] = install(self, game + SWATCH, h_swatch, (void **)&o_swatch, B_SWATCH, sizeof B_SWATCH);
  can_find = mem_read(game + FIND, b, 23) && is_find(b);
  hooks[2] = install(self, game + UI_COPY, h_ui_copy, (void **)&o_ui_copy, B_UI_COPY, sizeof B_UI_COPY);
  if (hooks[2] && (asks = TlsAlloc()) != TLS_OUT_OF_INDEXES) hooks[3] = install(self, game + UI_DATA, h_ui_data, (void **)&o_ui_data, B_UI_DATA, sizeof B_UI_DATA);
  can_sort = mem_read(game + ALLOC, b, sizeof B_ALLOC) && !memcmp(b, B_ALLOC, sizeof B_ALLOC);
  // both or neither: a GoPro that is asked about must also be able to answer
  if (mem_read(game + ITEM_INFO, b, sizeof B_NATIVE) && !memcmp(b, B_NATIVE, sizeof B_NATIVE)) hooks[4] = install(self, game + INV_ITEM, h_inv, (void **)&o_inv, B_NATIVE, sizeof B_NATIVE);
  if (hooks[4]) hooks[5] = install(self, game + ITEM_INFO, h_info, (void **)&o_info, B_NATIVE, sizeof B_NATIVE);
  char s[200]; snprintf(s, sizeof s, "ViceCityHelmets 1.0.1: wheel %s, tile colours %s, tile pictures %s, our own pictures %s, types %s, check mark and GoPros %s", hooks[0] ? "on" : "OFF", hooks[1] ? "on" : "OFF", hooks[3] ? "on" : "OFF", hooks[3] && can_find ? "on" : "OFF",
                               can_sort && hooks[5] ? "on" : "OFF", hooks[5] ? "on" : "OFF");
  say(s); line(s, (int)strlen(s));
}

BOOL WINAPI DllMain(HINSTANCE m, DWORD why, LPVOID r) {
  if (why == DLL_PROCESS_ATTACH) { self = m; DisableThreadLibraryCalls(m); }
  else if (why == DLL_PROCESS_DETACH && !r && hooked) {
    for (int i = 0; i < 6; i++) if (hooks[i]) hook_remove(hooks[i]);
    Sleep(30);
    if (asks != TLS_OUT_OF_INDEXES) TlsFree(asks);
    if (file != INVALID_HANDLE_VALUE) CloseHandle(file);
  }
  return TRUE;
}

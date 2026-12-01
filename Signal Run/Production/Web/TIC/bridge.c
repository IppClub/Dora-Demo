/* A video-only TIC-80 host for the film's embedded Lua .tic cartridge.
   Dora supplies the whole score. TIC writes the indexed VRAM, performs its
   own palette blit, and we return the active 240x136 area as contiguous RGBA. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "tic80/tic80.h"
#include "tic80/ext/png.h"

static tic80* machine;
static const unsigned char* cartridge;
static int cart_size, tick;
static u32 pixels[TIC80_WIDTH * TIC80_HEIGHT];
static char error_message[512];
static u64 counter(void* context) { (void)context; return tick < 0 ? 0 : (u64)tick; }
static u64 frequency(void* context) { (void)context; return TIC80_FRAMERATE; }
static void on_error(const char* msg) { snprintf(error_message, sizeof(error_message), "%s", msg); }
static void reset(void) {
    if (machine) tic80_delete(machine);
    tick = -1;
    error_message[0] = 0;
    machine = tic80_create(TIC80_SAMPLERATE, TIC80_PIXEL_COLOR_RGBA8888);
    machine->callback.error = on_error;
    tic80_load(machine, (void*)cartridge, cart_size);
}
void signal_open(const unsigned char* data, int size) {
    cartridge = data;
    cart_size = size;
    reset();
}
const char* signal_error(void) { return error_message; }
u32* signal_draw(int requested, int buttons) {
    if (requested < tick) reset();
    tic80_input input = {0};
    input.gamepads.first.data = (u8)buttons;
    while (tick < requested && !error_message[0]) {
        ++tick;
        tic80_tick(machine, input, counter, frequency);
    }
    if (error_message[0]) return NULL;
    for (int y = 0; y < TIC80_HEIGHT; ++y) {
        memcpy(pixels + y * TIC80_WIDTH,
            machine->screen + (y + TIC80_MARGIN_TOP) * TIC80_FULLWIDTH + TIC80_MARGIN_LEFT,
            TIC80_WIDTH * sizeof(u32));
    }
    return pixels;
}
void signal_close(void) {
    if (machine) tic80_delete(machine);
    machine = NULL;
    cartridge = NULL;
}
/* The curated cartridge is binary .tic; no PNG covers or audio renderer are loaded. */
png_buffer png_create(s32 count) { return (png_buffer){malloc(count), count}; }
png_buffer png_decode(png_buffer cover) { (void)cover; return (png_buffer){0}; }
typedef struct blip_t blip_t;
blip_t* blip_new(int length) { (void)length; return NULL; }
void blip_delete(blip_t* p) { (void)p; }
void blip_set_rates(blip_t* p, double c, double s) { (void)p; (void)c; (void)s; }

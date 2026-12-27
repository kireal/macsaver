#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>

// The engine owns its frame storage. Copy strokes before drawing the next frame.
typedef struct NCFrame NCFrame;
typedef struct {
    uint32_t scene, shuffle, interval, brightness, speed, fps, blackAfter;
} NCSettings;
typedef struct {
    const uint8_t *bytes;
    size_t count;
} NCText;
typedef struct {
    const void *strokes;
    size_t count;
    float brightness;
    bool finished;
} NCDrawing;

NCSettings nc_defaults(void);
NCSettings nc_normalize(NCSettings settings);
size_t nc_scene_count(void);
NCText nc_scene_text(uint32_t index, bool description);
NCFrame *nc_create(void);
void nc_destroy(NCFrame *frame);
// In gallery mode, seconds is the already speed-adjusted time of a single scene.
// In session mode, the Rust scheduler handles speed, fade, shuffle and blackout.
NCDrawing nc_render(NCFrame *frame, NCSettings settings, uint32_t width, uint32_t height,
                    double seconds, uint32_t seed, bool gallery, bool startSelected);

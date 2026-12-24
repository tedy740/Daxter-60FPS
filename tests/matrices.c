// Exercise the same transform code as the PSP with a synthetic GE list.
#include <assert.h>
#include <math.h>
#include <stdint.h>
#include <string.h>

static _Alignas(16) unsigned arena[0xf000 / 4];
#define PATCH_BASE ((uintptr_t)arena)
#include "../src/render/matrices.h"

static const Mat identity = {{1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0}};

static void check_rotation(void)
{
    Mat previous = identity, halfway;
    Mat quarter_turn = {{0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 0, 0}};
    U packet_words[12];
    send(packet_words, &quarter_turn, 0x3b000000);
    assert(midpoint(&halfway, &previous, packet_words, 1));
    float *v = halfway.v;
    assert(fabsf(dot(v, v) - 1.0f) < 1e-5f);
    assert(fabsf(dot(v, v + 3)) < 1e-5f);
    assert(v[0] > 0.7f && v[1] > 0.7f && v[8] > 0.99f);

    // Opposite poses make the average singular. Fall back to the current basis.
    Mat opposite = {{0, -1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0}};
    send(packet_words, &opposite, 0x3b000000);
    assert(midpoint(&halfway, &previous, packet_words, 1));
    assert(!memcmp(&halfway, &opposite, sizeof(Mat)));
}

static void check_pose(void)
{
    U bones[BONES][16] = {0}, root[12], shadow[12], cameras[VIEWS][12], *views[VIEWS];
    float eye[3] = {0};
    for (U i = 0; i < VIEWS; i++) {
        views[i] = cameras[i];
        send(views[i], &identity, 0x3d000000);
    }
    send(root, &identity, 0x3b000000);
    send(shadow, &identity, 0x3b000000);
    for (U i = 0; i < BONES; i++) {
        send(bones[i], &identity, 0x2b000000);
        bones[i][12] = 0x0b000000;
    }
    interpolate(bones[0], root, views, shadow, eye, 0);

    eye[0] = 2;
    root[9] = shadow[9] = pack(6, 0x3b000000);
    for (U i = 0; i < BONES; i++)
        bones[i][10] = pack(2 * (i + 1), 0x2b000000);
    interpolate(bones[0], root, views, shadow, eye, 1);

    assert(unpack(root[9]) == 2 && unpack(shadow[9]) == 3);
    assert(unpack(views[5][9]) == 1 && unpack(views[4][9]) == -1);
    assert(!memcmp(views[4], views[6], sizeof(root)));
    for (U i = 0; i < BONES; i++) {
        assert(packet(bones[i], 0x2b));
        assert(unpack(bones[i][10]) == i + 1);
        assert(S->bones[i].v[10] == 2 * (i + 1));
        assert(bones[i][12] == 0x0b000000);
    }

    // Camera-only recovery must not blend the newly visible body.
    root[9] = pack(10, 0x3b000000);
    bones[0][10] = pack(20, 0x2b000000);
    interpolate(bones[0], root, views, NULL, eye, 2);
    assert(unpack(root[9]) == 10 && unpack(bones[0][10]) == 20);
    assert(S->bones[0].v[10] == 20);
}

int main(void)
{
    assert(ram(0x08804000, 4) && !ram(0x08804001, 4));
    assert(ram(0x09fffffc, 4) && !ram(0x09fffffc, 8));
    check_rotation();
    check_pose();
    return 0;
}

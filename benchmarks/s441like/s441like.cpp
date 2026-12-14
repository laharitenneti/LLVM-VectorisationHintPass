#include <iostream>
#include <chrono>
#include <cstdlib>

//array size can be changed at compile time with -DN=32000
#ifndef N
#define N 200000
#endif
//keeping the total work the same whatever N is
#define REPS (200000000 / N)

float a[N], b[N], c[N], d[N];
int m[N];

//3 paths, comparing ints (same as paths3 in Entry 10)
void paths3_int() {
    for (int i = 0; i < N; i++) {
        if (m[i] == 0)      a[i] += b[i] * c[i];
        else if (m[i] == 1) a[i] += b[i] * b[i];
        else                a[i] += c[i] * c[i];
    }
}

//3 paths, comparing floats (same as TSVC's s441)
void paths3_float() {
    for (int i = 0; i < N; i++) {
        if (d[i] < 0)       a[i] += b[i] * c[i];
        else if (d[i] == 0) a[i] += b[i] * b[i];
        else                a[i] += c[i] * c[i];
    }
}

int main(int argc, char *argv[]) {
    //0 = compare ints, 1 = compare floats, given on the command line
    int useFloat = (argc > 1) ? atoi(argv[1]) : 0;

    for (int i = 0; i < N; i++) {
        a[i] = 1.0f;
        b[i] = 0.5f;
        c[i] = 0.25f;
        //three equal sorted blocks: m = 0, 1, 2 and d = -1, 0, +1 (like s441)
        m[i] = (int)((long long)i * 3 / N);
        d[i] = (float)(m[i] - 1);
    }

    auto start = std::chrono::high_resolution_clock::now();
    for (int r = 0; r < REPS; r++) {
        if (useFloat) paths3_float();
        else paths3_int();
    }
    auto end = std::chrono::high_resolution_clock::now();

    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(end - start).count();
    std::cout << ms << " ms\n";
    //printing a result so the compiler can't throw the loops away
    std::cout << "check: " << a[0] << " " << a[N - 1] << "\n";
    return 0;
}


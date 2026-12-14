#include <iostream>
#include <chrono>
#include <cstdlib>

#define N 200000
#define REPS 1000

float a[N], b[N], c[N], d[N];
int m[N];

//1 path: the if is always true (m is all 0)
void paths1() {
    for (int i = 0; i < N; i++) {
        if (m[i] == 0) a[i] += b[i] * c[i];
    }
}

//2 paths: first half takes one, second half the other
void paths2() {
    for (int i = 0; i < N; i++) {
        if (m[i] == 0) a[i] += b[i] * c[i];
        else           a[i] += b[i] * b[i];
    }
}

//3 paths: like s441
void paths3() {
    for (int i = 0; i < N; i++) {
        if (m[i] == 0)      a[i] += b[i] * c[i];
        else if (m[i] == 1) a[i] += b[i] * b[i];
        else                a[i] += c[i] * c[i];
    }
}

//4 paths
void paths4() {
    for (int i = 0; i < N; i++) {
        if (m[i] == 0)      a[i] += b[i] * c[i];
        else if (m[i] == 1) a[i] += b[i] * b[i];
        else if (m[i] == 2) a[i] += c[i] * c[i];
        else                a[i] += b[i] * d[i];
    }
}

int main(int argc, char *argv[]) {
    //number of paths (1 to 4), given on the command line
    int p = (argc > 1) ? atoi(argv[1]) : 1;

    for (int i = 0; i < N; i++) {
        a[i] = 1.0f;
        b[i] = 0.5;
        c[i] = 0.25f;
        d[i] = 0.125f;
        //split the elements into p equal blocks: block 0 takes path 0, block 1 takes path 1, ...
        m[i] = (int)((long long)i * p / N);
    }

    auto start = std::chrono::high_resolution_clock::now();
    for (int r = 0; r < REPS; r++) {
        if (p == 1) paths1();
        else if (p == 2) paths2();
        else if (p == 3) paths3();
        else paths4();
    }
    auto end = std::chrono::high_resolution_clock::now();

    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(end - start).count();
    std::cout << ms << " ms\n";
    //printing a result so the compiler can't throw the loops away
    std::cout << "check: " << a[0] << " " << a[N - 1] << "\n";
    return 0;
}


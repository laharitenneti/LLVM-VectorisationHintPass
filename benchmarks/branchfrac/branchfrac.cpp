#include <iostream>
#include <chrono>
#include <cstdlib>

#define N 200000
#define REPS 1000

float a[N], b[N], c[N], d[N], m[N];

int main(int argc, char *argv[]) {
    //percentage of elements that go into the if (0 to 100), given on the command line
    int pct = (argc > 1) ? atoi(argv[1]) : 100;
    int cut = (long long)N * pct / 100;

    //same starting values as TSVC's s253
    for (int i = 0; i < N; i++) {
        a[i] = 1.0f;
        b[i] = 0.000001f;
        c[i] = 1.0f;
        d[i] = 1.0f / (i + 1);
        //first pct% of elements pass the if, the rest don't (kept in one block so the branch is easy to predict)
        m[i] = (i < cut) ? 1.0f : -1.0f;
    }

    auto start = std::chrono::high_resolution_clock::now();
    for (int r = 0; r < REPS; r++) {
        //the loop being tested: s253's body, but the if checks m instead of a
        for (int i = 0; i < N; i++) {
            if (m[i] > 0) {
                float s = a[i] - b[i] * d[i];
                c[i] += s;
                a[i] = s;
            }
        }
    }
    auto end = std::chrono::high_resolution_clock::now();

    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(end - start).count();
    std::cout << ms << " ms\n";
    //printing a result so the compiler can't throw the loop away
    std::cout << "check: " << c[N / 2] << "\n";
    return 0;
}


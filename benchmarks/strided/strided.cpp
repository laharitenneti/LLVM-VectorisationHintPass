#include <iostream>
#include <chrono>
using namespace std;

const int N = 200000;
const int STRIDE = 8;

//reads and writes every 8th element instead of every element
void strided_add(float *A, float *B, float *C) {
    for (int i = 0; i < N; i++) {
        C[i * STRIDE] = A[i * STRIDE] + B[i * STRIDE];
    }
}

int main() {
    static float A[N * STRIDE], B[N * STRIDE], C[N * STRIDE];

    for (int i = 0; i < N * STRIDE; i++) {
        A[i] = i % 100;
        B[i] = i % 7;
    }

    auto start = chrono::high_resolution_clock::now();
    for (int t = 0; t < 1000; t++)
        strided_add(A, B, C);
    auto end = chrono::high_resolution_clock::now();

    cout << chrono::duration_cast<chrono::milliseconds>(end - start).count() << " ms\n";
    cout << C[8000] << "\n";  //to check all three versions give the same answer

    return 0;
}

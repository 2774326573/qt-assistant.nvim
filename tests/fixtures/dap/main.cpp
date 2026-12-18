#include <QCoreApplication>
#include <cstdio>

int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    int counter = 41;
    counter += 1; // DAP breakpoint
    std::printf("counter=%d\n", counter); // DAP step
    return counter == 42 && !QCoreApplication::applicationFilePath().isEmpty() ? 0 : 1;
}

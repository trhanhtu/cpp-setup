// Build command (after running install-cpp-raylib.cmd):
//   g++ -std=c++20 main.cpp -ID:\dev\raylib\include -LD:\dev\raylib\lib -lraylib -lopengl32 -lgdi32 -lwinmm -o app.exe
// (Replace D:\dev with your chosen install root if installed elsewhere.)

#include "raylib.h"

int main() {
    const int screenWidth = 800;
    const int screenHeight = 450;

    InitWindow(screenWidth, screenHeight, "C++ & Raylib Starter - Ep01 (Xin chao!)");
    SetTargetFPS(60);

    while (!WindowShouldClose()) {
        BeginDrawing();
            ClearBackground(RAYWHITE);
            DrawText("Hello C++ & Raylib!", 225, 160, 32, DARKBLUE);
            DrawText("Xin chao lap trinh C++ & Raylib - Ep01!", 165, 210, 22, DARKGRAY);
            DrawText("Press ESC or close window to exit (Nhan ESC de thoat).", 140, 265, 18, GRAY);
        EndDrawing();
    }

    CloseWindow();
    return 0;
}
